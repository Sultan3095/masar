"""Fleet Track REST API. Call as /api/method/fleet_track.fleet_track.api.<name>.
UNTESTED against a live site."""
import json

import frappe
from frappe import _
from frappe.utils import add_days, get_datetime, now_datetime


def _haversine_m(lat1, lng1, lat2, lng2):
    """Distance in meters between two GPS points."""
    from math import asin, cos, radians, sin, sqrt

    la1, lo1, la2, lo2 = radians(lat1), radians(lng1), radians(lat2), radians(lng2)
    h = sin((la2 - la1) / 2) ** 2 + cos(la1) * cos(la2) * sin((lo2 - lo1) / 2) ** 2
    return 6371000 * 2 * asin(sqrt(h))


def _stop_location(drv, delivery_note):
    """The saved customer coordinates of this driver's stop for the Delivery Note (latest trip), or None."""
    rows = frappe.db.sql(
        """SELECT s.lat, s.lng FROM `tabDelivery Stop` s JOIN `tabDelivery Trip` t ON t.name = s.parent
           WHERE s.delivery_note = %s AND t.driver = %s AND t.docstatus < 2
           ORDER BY t.departure_time DESC LIMIT 1""", (delivery_note, drv), as_dict=True)
    if rows and rows[0].get("lat") and rows[0].get("lng"):
        return rows[0]["lat"], rows[0]["lng"]
    return None


def _driver_for_user():
    emp = frappe.db.get_value("Employee", {"user_id": frappe.session.user}, "name")
    drv = frappe.db.get_value("Driver", {"employee": emp}, "name") if emp else None
    if not drv:
        frappe.throw(_("No Driver is linked to this user"), frappe.PermissionError)
    return drv


def _own_delivery_note(drv, delivery_note):
    """A driver may only report on Delivery Notes that are stops on their own (not cancelled) Delivery Trips."""
    ok = frappe.db.sql(
        """SELECT 1 FROM `tabDelivery Stop` s JOIN `tabDelivery Trip` t ON t.name = s.parent
           WHERE s.delivery_note = %s AND t.driver = %s AND t.docstatus < 2 LIMIT 1""", (delivery_note, drv))
    if not ok:
        frappe.throw(_("This Delivery Note is not on one of your trips"), frappe.PermissionError)


@frappe.whitelist()
def whoami():
    """Who is logged in and what the app should show: driver screens, manager screens or both."""
    user = frappe.session.user
    roles = set(frappe.get_roles(user))
    emp = frappe.db.get_value("Employee", {"user_id": user}, "name")
    drv = frappe.db.get_value("Driver", {"employee": emp}, "name") if emp else None
    mgr = bool(roles & {"Fleet Manager", "System Manager"})
    acc = bool(roles & {"Accounts Manager", "Accounts User"})
    return {"user": user, "full_name": frappe.db.get_value("User", user, "full_name"),
            "driver": drv, "is_driver": bool(drv),
            "is_manager": mgr, "is_accountant": acc,
            "can_see_reports": mgr or acc}


@frappe.whitelist()
def my_trips():
    """Today's Delivery Trips with stops for the logged-in driver."""
    drv = _driver_for_user()
    trips = frappe.get_all(
        "Delivery Trip",
        filters={"driver": drv, "docstatus": ["<", 2], "departure_time": [">=", frappe.utils.today()]},
        fields=["name", "status", "departure_time", "vehicle"],
    )
    for t in trips:
        t["stops"] = frappe.get_all(
            "Delivery Stop",
            filters={"parent": t["name"]},
            fields=["idx", "customer", "address", "delivery_note", "visited", "estimated_arrival", "lat", "lng"],
            order_by="idx asc",
        )
    return trips


@frappe.whitelist(methods=["POST"])
def push_locations(points):
    """Batch upload. points: JSON list of {recorded_at, latitude, longitude,
    accuracy_m, speed_mps, battery_pct, is_mock, delivery_trip}.
    Safe to retry: duplicates (same driver+recorded_at) are skipped."""
    drv = _driver_for_user()
    if isinstance(points, str):
        points = json.loads(points)
    if len(points) > 500:
        frappe.throw(_("Max 500 points per batch"))
    saved = 0
    for p in points:
        ts = get_datetime(p["recorded_at"])
        if frappe.db.exists("Driver Location Log", {"driver": drv, "recorded_at": ts}):
            continue
        frappe.get_doc({
            "doctype": "Driver Location Log", "driver": drv,
            "delivery_trip": p.get("delivery_trip"), "recorded_at": ts,
            "latitude": p["latitude"], "longitude": p["longitude"],
            "accuracy_m": p.get("accuracy_m"), "speed_mps": p.get("speed_mps"),
            "battery_pct": p.get("battery_pct"), "is_mock": 1 if p.get("is_mock") else 0,
        }).insert(ignore_permissions=True)
        saved += 1
    return {"received": len(points), "saved": saved}


@frappe.whitelist(methods=["POST"])
def report_stop(delivery_note, status, latitude=None, longitude=None,
                failure_reason=None, cash_collected=0, signature=None, photo=None, client_ref=None):
    """Driver reports Arrived / Delivered / Failed for a Delivery Note.
    client_ref is an id the app makes once per report: sending the same one again (after a dropped
    connection, or from the offline queue) returns the first result and creates nothing twice."""
    drv = _driver_for_user()
    if client_ref:
        old = frappe.db.get_value("Delivery Proof", {"client_ref": client_ref, "driver": drv}, ["name", "payment_entry"], as_dict=True)
        if old:
            out = {"proof": old.name, "duplicate": True}
            if old.payment_entry:
                out["payment_entry"] = old.payment_entry
            return out
    if status not in ("Arrived", "Delivered", "Failed"):
        frappe.throw(_("Invalid status"))
    if status == "Failed" and not failure_reason:
        frappe.throw(_("Failure reason is required"))
    _own_delivery_note(drv, delivery_note)
    # A visit is recorded only at the customer: within the allowed distance of the stop's saved
    # coordinates (Masar Settings, default 100 m). Stops without saved coordinates are allowed and
    # left unverified. GPS-less reports on a located stop are refused.
    geo_verified, distance_m = 0, None
    stop_loc = _stop_location(drv, delivery_note)
    if stop_loc:
        if latitude is None or longitude is None:
            frappe.throw(_("Your location is required: a visit is recorded only at the customer"))
        distance_m = _haversine_m(float(latitude), float(longitude), stop_loc[0], stop_loc[1])
        radius = float(frappe.db.get_single_value("Masar Settings", "max_visit_distance_m") or 100)
        if distance_m > radius:
            frappe.throw(
                _("You are {0} m from the customer. A visit is recorded only within {1} m.").format(
                    int(distance_m), int(radius)))
        geo_verified = 1
    proof = frappe.get_doc({
        "doctype": "Delivery Proof", "delivery_note": delivery_note, "driver": drv,
        "geo_verified": geo_verified, "distance_m": distance_m,
        "status": status, "failure_reason": failure_reason,
        "latitude": latitude, "longitude": longitude,
        "cash_collected": cash_collected, "signature": signature, "photo": photo,
        "shift": frappe.db.get_value("Driver Shift", {"driver": drv, "status": "Open"}, "name"),
        "client_ref": client_ref,
    }).insert(ignore_permissions=True)
    out = {"proof": proof.name}
    if status == "Delivered" and (cash_collected or 0) > 0:
        # Drivers have no accounting permissions; the draft is built by the system on their behalf.
        # The driver and proof are recorded in the draft's remarks.
        user = frappe.session.user
        frappe.set_user("Administrator")
        try:
            pe, warning = _cash_payment_draft(proof)
        finally:
            frappe.set_user(user)
        if pe:
            proof.db_set("payment_entry", pe)
            out["payment_entry"] = pe
        if warning:
            out["payment_warning"] = warning
    return out


def _cash_payment_draft(proof):
    """Create a DRAFT Payment Entry for cash the driver collected. Never submits.
    Uses the company's default Cash mode of payment and cash account; creates nothing if missing.
    Returns (payment_entry_name or None, warning or None)."""
    from erpnext.accounts.party import get_party_account

    dn = frappe.db.get_value("Delivery Note", proof.delivery_note, ["customer", "company"], as_dict=True)
    if not dn:
        return None, "Delivery Note not found, no Payment Entry created"
    company = dn.company
    cash_account = frappe.db.get_value("Mode of Payment Account", {"parent": "Cash", "company": company}, "default_account") \
        if frappe.db.exists("Mode of Payment", "Cash") else None
    cash_account = cash_account or frappe.db.get_value("Company", company, "default_cash_account")
    if not frappe.db.exists("Mode of Payment", "Cash") or not cash_account:
        return None, "Company has no default Cash mode of payment/cash account: no Payment Entry created"
    inv = frappe.db.sql(
        """SELECT si.name, si.outstanding_amount, si.currency FROM `tabSales Invoice` si
           WHERE si.docstatus = 1 AND si.is_return = 0 AND si.customer = %s AND EXISTS (
             SELECT 1 FROM `tabSales Invoice Item` i WHERE i.parent = si.name AND i.delivery_note = %s)
           ORDER BY si.posting_date DESC LIMIT 1""", (dn.customer, proof.delivery_note), as_dict=True)
    inv = inv[0] if inv else None
    company_cur = frappe.db.get_value("Company", company, "default_currency")
    amount = proof.cash_collected  # in the invoice's currency when an invoice exists, else the customer account's currency
    drv = frappe.db.get_value("Driver", proof.driver, "full_name") or proof.driver
    remarks = (f"Masar cash collection. Driver: {drv} ({proof.driver}). Delivery Note: {proof.delivery_note}. "
               f"Delivery Proof: {proof.name}. Collected at: {proof.creation}.")
    warning = None
    if inv and (inv.outstanding_amount or 0) > 0:
        # ERPNext builds the entry itself, so exchange rates and both currencies are handled by its own logic.
        from erpnext.accounts.doctype.payment_entry.payment_entry import get_payment_entry

        alloc = min(amount, inv.outstanding_amount)
        pe = get_payment_entry("Sales Invoice", inv.name, party_amount=alloc, bank_account=cash_account)
        pe.mode_of_payment = "Cash"
        if amount > alloc:
            warning = f"Cash {amount} is more than the invoice outstanding {alloc}: draft covers {alloc} only"
    else:
        from erpnext.setup.utils import get_exchange_rate

        paid_from = get_party_account("Customer", dn.customer, company)
        pc = frappe.db.get_value("Account", paid_from, "account_currency") or company_cur
        tc = frappe.db.get_value("Account", cash_account, "account_currency") or company_cur
        try:
            src = 1 if pc == company_cur else get_exchange_rate(pc, company_cur, frappe.utils.today())
            tgt = 1 if tc == company_cur else get_exchange_rate(tc, company_cur, frappe.utils.today())
        except Exception:
            src = tgt = 0
        if not src or not tgt:
            return None, f"No exchange rate for {pc}/{tc} to {company_cur}: no Payment Entry created"
        pe = frappe.get_doc({
            "doctype": "Payment Entry", "payment_type": "Receive", "party_type": "Customer", "party": dn.customer,
            "company": company, "mode_of_payment": "Cash", "posting_date": frappe.utils.today(),
            "paid_from": paid_from, "paid_to": cash_account, "paid_from_account_currency": pc,
            "paid_to_account_currency": tc, "source_exchange_rate": src, "target_exchange_rate": tgt,
            "paid_amount": amount, "received_amount": round(amount * src / tgt, 2),
        })
        warning = "No open invoice for this delivery: draft is an unallocated advance"
    pe.reference_no = proof.name
    pe.reference_date = frappe.utils.today()
    pe.remarks = remarks
    pe.insert(ignore_permissions=True)  # draft; the accountant reviews and submits
    # ERPNext rewrites remarks while validating; keep the trace (driver, delivery note, proof) on the draft
    pe.db_set("remarks", remarks, update_modified=False)
    return pe.name, warning


@frappe.whitelist()
def live_positions():
    """Latest point per driver in the last 15 minutes. For the manager map."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    rows = frappe.db.sql(
        """SELECT l.driver, l.latitude, l.longitude, l.recorded_at, l.speed_mps, l.battery_pct, l.is_mock
           FROM `tabDriver Location Log` l
           JOIN (SELECT driver, MAX(recorded_at) m FROM `tabDriver Location Log`
                 WHERE recorded_at >= DATE_SUB(NOW(), INTERVAL 1 DAY) GROUP BY driver) x
             ON x.driver = l.driver AND x.m = l.recorded_at""",
        as_dict=True,
    )
    now = now_datetime()
    for r in rows:
        age = (now - get_datetime(r["recorded_at"])).total_seconds()
        r["state"] = "offline" if age > 900 else ("stopped" if (r["speed_mps"] or 0) < 0.5 else "moving")
    return rows


@frappe.whitelist()
def trip_track(delivery_trip):
    """Ordered points for route replay."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    return frappe.get_all(
        "Driver Location Log", filters={"delivery_trip": delivery_trip},
        fields=["recorded_at", "latitude", "longitude", "speed_mps"], order_by="recorded_at asc", limit=20000,
    )


def archive_old_logs():
    """Delete location points older than 90 days."""
    frappe.db.delete("Driver Location Log", {"recorded_at": ["<", add_days(now_datetime(), -90)]})


@frappe.whitelist()
def kpis():
    """Numbers for the manager dashboard (today)."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    today = frappe.utils.today()
    live = live_positions()
    proofs = frappe.get_all("Delivery Proof", filters={"creation": [">=", today]},
                            fields=["status", "cash_collected"])
    delivered = [p for p in proofs if p["status"] == "Delivered"]
    return {
        "drivers_active": len([x for x in live if x["state"] != "offline"]),
        "drivers_total": len(live),
        "delivered": len(delivered),
        "failed": len([p for p in proofs if p["status"] == "Failed"]),
        "cash_collected": sum((p["cash_collected"] or 0) for p in delivered),
    }


@frappe.whitelist()
def alerts():
    """Simple alerts: drivers offline > 10 min, or stopped (speed ~0) for > 20 min."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    now = now_datetime()
    out = []
    for r in live_positions():
        age = (now - get_datetime(r["recorded_at"])).total_seconds() / 60
        if age > 10:
            out.append({"driver": r["driver"], "type": "offline", "minutes": int(age)})
            continue
        if (r["speed_mps"] or 0) < 0.5:
            since = frappe.db.sql(
                """SELECT MIN(recorded_at) FROM `tabDriver Location Log`
                   WHERE driver=%s AND recorded_at >= DATE_SUB(%s, INTERVAL 60 MINUTE)
                   AND recorded_at > COALESCE((SELECT MAX(recorded_at) FROM `tabDriver Location Log`
                        WHERE driver=%s AND speed_mps >= 0.5), '2000-01-01')""",
                (r["driver"], now, r["driver"]))[0][0]
            if since:
                stopped = (now - get_datetime(since)).total_seconds() / 60
                if stopped > 20:
                    out.append({"driver": r["driver"], "type": "stopped", "minutes": int(stopped)})
    return out


def _drivers_active_on(day):
    """Every driver with any trace on a date: a trip, a shift, a location point or a delivery proof."""
    d = set(frappe.db.sql_list(
        "SELECT DISTINCT driver FROM `tabDelivery Trip` WHERE DATE(departure_time) = %s AND docstatus < 2", day))
    d |= set(frappe.db.sql_list(
        "SELECT DISTINCT driver FROM `tabDriver Shift` WHERE DATE(start_time) = %s", day))
    d |= set(frappe.db.sql_list(
        "SELECT DISTINCT driver FROM `tabDriver Location Log` WHERE DATE(recorded_at) = %s", day))
    d |= set(frappe.db.sql_list(
        "SELECT DISTINCT driver FROM `tabDelivery Proof` WHERE DATE(creation) = %s", day))
    return sorted(x for x in d if x)


@frappe.whitelist()
def team_today():
    """Today's team for the manager: every active driver with shift state, live signal state,
    planned stops and today's delivery counts."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    today = frappe.utils.today()
    now = now_datetime()
    out = []
    for drv in _drivers_active_on(today):
        open_sh = frappe.get_all("Driver Shift", filters={"driver": drv, "status": "Open"},
                                 fields=["name", "start_time"], order_by="start_time desc", limit=1)
        today_sh = frappe.get_all("Driver Shift", filters={"driver": drv, "start_time": [">=", today]},
                                  fields=["name", "status", "start_time"], order_by="start_time desc", limit=1)
        sh = open_sh[0] if open_sh else (today_sh[0] if today_sh else None)
        last = frappe.get_all("Driver Location Log", filters={"driver": drv, "recorded_at": [">=", today]},
                              fields=["recorded_at", "speed_mps"], order_by="recorded_at desc", limit=1)
        state, last_seen = "no_signal", None
        if last:
            last_seen = str(last[0]["recorded_at"])
            age = (now - get_datetime(last[0]["recorded_at"])).total_seconds()
            state = "offline" if age > 900 else ("stopped" if (last[0]["speed_mps"] or 0) < 0.5 else "moving")
        proofs = frappe.get_all("Delivery Proof", filters={"driver": drv, "creation": [">=", today]},
                                fields=["status", "cash_collected"])
        planned = frappe.db.sql(
            """SELECT COUNT(*) FROM `tabDelivery Stop` s JOIN `tabDelivery Trip` t ON t.name = s.parent
               WHERE t.driver = %s AND DATE(t.departure_time) = %s AND t.docstatus < 2""", (drv, today))[0][0]
        out.append({
            "driver": drv,
            "driver_name": frappe.db.get_value("Driver", drv, "full_name") or drv,
            "state": state,
            "last_seen": last_seen,
            "shift": sh["name"] if sh else None,
            "shift_status": ("Open" if open_sh else (today_sh[0]["status"] if today_sh else "None")),
            "shift_start": (str(sh["start_time"]) if sh else None),
            "planned": planned or 0,
            "delivered": len([p for p in proofs if p["status"] == "Delivered"]),
            "failed": len([p for p in proofs if p["status"] == "Failed"]),
            "arrived": len([p for p in proofs if p["status"] == "Arrived"]),
            "cash": sum((p["cash_collected"] or 0) for p in proofs if p["status"] == "Delivered"),
        })
    return out


@frappe.whitelist()
def routes_visits(date=None):
    """One day per driver: the ordered GPS route (the polyline), the visits (delivery proofs)
    and the distance driven. For the manager's routes & visits screen."""
    frappe.only_for(("Fleet Manager", "System Manager"))
    from math import asin, cos, radians, sin, sqrt

    day = frappe.utils.getdate(date) if date else frappe.utils.today()
    start, end = f"{day} 00:00:00", f"{day} 23:59:59"
    out = []
    for drv in _drivers_active_on(day):
        pts = frappe.get_all(
            "Driver Location Log",
            filters={"driver": drv, "recorded_at": ["between", [start, end]]},
            fields=["recorded_at", "latitude", "longitude", "speed_mps"],
            order_by="recorded_at asc", limit=20000)
        if len(pts) > 1500:  # decimate evenly so the phone map stays fast
            step = -(-len(pts) // 1500)
            pts = pts[::step]
        dist = 0.0
        for a, b in zip(pts, pts[1:]):
            la1, lo1, la2, lo2 = (radians(a["latitude"]), radians(a["longitude"]),
                                  radians(b["latitude"]), radians(b["longitude"]))
            h = sin((la2 - la1) / 2) ** 2 + cos(la1) * cos(la2) * sin((lo2 - lo1) / 2) ** 2
            dist += 6371 * 2 * asin(sqrt(h))
        visits = frappe.get_all(
            "Delivery Proof",
            filters={"driver": drv, "creation": ["between", [start, end]]},
            fields=["name", "status", "creation", "latitude", "longitude", "delivery_note",
                    "cash_collected", "failure_reason"],
            order_by="creation asc")
        for v in visits:
            v["creation"] = str(v["creation"])
            cust = frappe.db.get_value("Delivery Note", v["delivery_note"], "customer") if v["delivery_note"] else None
            v["customer"] = cust
            v["customer_name"] = (frappe.db.get_value("Customer", cust, "customer_name") or cust) if cust else None
        for p in pts:
            p["recorded_at"] = str(p["recorded_at"])
        out.append({
            "driver": drv,
            "driver_name": frappe.db.get_value("Driver", drv, "full_name") or drv,
            "points": pts,
            "visits": visits,
            "distance_km": round(dist, 1),
        })
    return out


@frappe.whitelist(methods=["POST"])
def attach_proof(proof, kind, filename, content_b64):
    """Attach a signature or photo (base64) to a Delivery Proof created by this driver."""
    import base64

    drv = _driver_for_user()
    if kind not in ("signature", "photo"):
        frappe.throw(_("Invalid kind"))
    doc = frappe.get_doc("Delivery Proof", proof)
    if doc.driver != drv:
        frappe.throw(_("Not your delivery"), frappe.PermissionError)
    data = base64.b64decode(content_b64)
    if len(data) > 5 * 1024 * 1024:
        frappe.throw(_("File too large"))
    f = frappe.get_doc({"doctype": "File", "file_name": filename, "content": data,
                        "attached_to_doctype": "Delivery Proof", "attached_to_name": proof,
                        "attached_to_field": kind, "is_private": 1}).insert(ignore_permissions=True)
    doc.db_set(kind, f.file_url)
    invoices = []
    if kind == "signature":
        # the customer's signature also lands on every submitted Sales Invoice linked to this delivery
        invoices = frappe.db.sql_list(
            """SELECT DISTINCT i.parent FROM `tabSales Invoice Item` i
               JOIN `tabSales Invoice` si ON si.name = i.parent
               WHERE i.delivery_note = %s AND si.docstatus = 1""", doc.delivery_note)
        for inv in invoices:
            frappe.get_doc({"doctype": "File", "file_name": filename, "content": data,
                            "attached_to_doctype": "Sales Invoice", "attached_to_name": inv,
                            "is_private": 1}).insert(ignore_permissions=True)
    if doc.payment_entry and frappe.db.get_value("Payment Entry", doc.payment_entry, "docstatus") == 0:
        rem = frappe.db.get_value("Payment Entry", doc.payment_entry, "remarks") or ""
        frappe.db.set_value("Payment Entry", doc.payment_entry, "remarks", f"{rem} {kind.capitalize()}: {f.file_url}")
    out = {"file_url": f.file_url}
    if invoices:
        out["invoices"] = invoices
    return out


@frappe.whitelist()
def invoice_trace(invoice):
    """Everything linked to one Sales Invoice: payments, credit notes, delivery notes,
    delivery proofs and drivers. Needs read access to the invoice."""
    frappe.has_permission("Sales Invoice", "read", doc=invoice, throw=True)
    si = frappe.db.get_value(
        "Sales Invoice", invoice,
        ["name", "customer", "customer_name", "posting_date", "due_date", "base_grand_total",
         "outstanding_amount", "status", "currency", "conversion_rate"], as_dict=True)
    if not si:
        frappe.throw(_("Invoice not found"))
    payments = frappe.db.sql(
        """SELECT pe.name, pe.posting_date, pe.mode_of_payment, pe.reference_no, per.allocated_amount
           FROM `tabPayment Entry Reference` per JOIN `tabPayment Entry` pe ON pe.name = per.parent
           WHERE per.reference_doctype = 'Sales Invoice' AND per.reference_name = %s
             AND pe.docstatus = 1 AND pe.payment_type = 'Receive' ORDER BY pe.posting_date""",
        invoice, as_dict=True)
    credit_notes = frappe.get_all(
        "Sales Invoice", filters={"return_against": invoice, "docstatus": 1, "is_return": 1},
        fields=["name", "posting_date", "base_grand_total"])
    dns = frappe.db.sql_list(
        "SELECT DISTINCT delivery_note FROM `tabSales Invoice Item` WHERE parent = %s AND IFNULL(delivery_note, '') != ''",
        invoice)
    deliveries = []
    for dn in dns:
        proofs = frappe.get_all(
            "Delivery Proof", filters={"delivery_note": dn},
            fields=["name", "driver", "status", "creation", "failure_reason", "latitude", "longitude",
                    "cash_collected", "signature", "photo", "payment_entry"], order_by="creation asc")
        for p in proofs:
            p["driver_name"] = frappe.db.get_value("Driver", p["driver"], "full_name")
        deliveries.append({"delivery_note": dn, "proofs": proofs})
    drivers = sorted({p["driver"] for d in deliveries for p in d["proofs"]})
    cash = sum((p["cash_collected"] or 0) for d in deliveries for p in d["proofs"] if p["status"] == "Delivered")
    return {"invoice": si, "payments": payments, "credit_notes": credit_notes,
            "deliveries": deliveries, "drivers": drivers, "driver_cash_reported": cash}


@frappe.whitelist()
def sales_vs_collected(from_date, to_date, group_by="Customer", customer=None, driver=None, company=None):
    """Same numbers as the ERPNext "Sales vs Collected" report, for the manager app."""
    frappe.only_for(("Fleet Manager", "Accounts Manager", "Accounts User", "System Manager"))
    from fleet_track.fleet_track.report.sales_vs_collected.sales_vs_collected import execute

    company = company or frappe.defaults.get_user_default("Company") or frappe.db.get_value("Company", {}, "name")
    cols, rows, msg, _chart, _summary = execute({"company": company, "from_date": from_date, "to_date": to_date,
                               "group_by": group_by, "customer": customer or None, "driver": driver or None})
    out = {"company": company, "currency": frappe.db.get_value("Company", company, "default_currency"),
           "rows": rows, "note": msg}
    for k in ("sold", "collected", "deductions", "other", "outstanding"):
        out["total_" + k] = sum((r.get(k) or 0) for r in rows)
    return out


@frappe.whitelist()
def shift_close(from_date, to_date, driver=None, customer=None, shift=None, group_by="Shift & Customer"):
    """Per driver, per customer cash for the manager app (same data as the Driver Shift Close report)."""
    frappe.only_for(("Fleet Manager", "Accounts Manager", "Accounts User", "System Manager"))
    from fleet_track.fleet_track.report.driver_shift_close.driver_shift_close import get_data

    rows = get_data(from_date, to_date, driver or None, customer or None, shift or None, group_by)
    return {"group_by": group_by, "rows": [{k: (str(v) if k in ("start_time", "end_time") and v else v) for k, v in r.items()} for r in rows],
            "grand_total": sum(r["cash"] for r in rows)}


# The reports the manager app may open. Anything else is refused, so the app can never run an arbitrary report.
APP_REPORTS = (
    "Customer Statement",
    "Supplier Statement",
    "Customers and Suppliers",
    "Monthly Revenue and Collection",
    "Overdue Debts",
    "Item Cost Breakdown",
    "Driver Shift Close",
    "Driver Efficiency",
)


@frappe.whitelist()
def report_rows(report, filters=None):
    """One of the Masar reports, run by ERPNext's own report runner, shaped for the app: columns, rows, summary cards."""
    frappe.only_for(("Fleet Manager", "Accounts Manager", "Accounts User", "System Manager"))
    if report not in APP_REPORTS:
        frappe.throw(_("This report is not available in the app"), frappe.PermissionError)
    if isinstance(filters, str):
        filters = json.loads(filters)
    filters = dict(filters or {})
    if not filters.get("company"):
        filters["company"] = frappe.defaults.get_user_default("Company") or frappe.db.get_value("Company", {}, "name")
    from frappe.desk.query_report import run as run_query_report

    res = run_query_report(report, filters=filters, ignore_prepared_report=True) or {}
    cols = []
    for col in res.get("columns") or []:
        if isinstance(col, (list, tuple)):  # old-style [label, fieldname, type, width]
            label, fieldname, ftype = (list(col) + [None, None, None])[:3]
            cols.append({"label": label or fieldname, "fieldname": fieldname, "fieldtype": ftype or "Data"})
        else:
            cols.append({"label": col.get("label") or col.get("fieldname"),
                         "fieldname": col.get("fieldname"), "fieldtype": col.get("fieldtype") or "Data"})
    rows = []
    for r in res.get("result") or []:
        if isinstance(r, dict):
            rows.append(r)
        else:  # list-of-lists results line up with the columns
            rows.append({c["fieldname"]: v for c, v in zip(cols, r) if c["fieldname"]})
    return {"report": report, "columns": cols, "rows": rows,
            "summary": res.get("report_summary") or [], "chart": res.get("chart")}


@frappe.whitelist()
def dashboard(from_date=None, to_date=None, company=None):
    """KPIs and chart data for the manager app (same numbers as the ERPNext Masar dashboard)."""
    frappe.only_for(("Fleet Manager", "Accounts Manager", "Accounts User", "System Manager"))
    from fleet_track.fleet_track import metrics

    return metrics.dashboard(from_date, to_date, company)



def _shift_numbers(shift):
    rows = frappe.get_all("Delivery Proof", filters={"shift": shift}, fields=["status", "cash_collected"])
    return {
        "cash_total": sum((r["cash_collected"] or 0) for r in rows if r["status"] == "Delivered"),
        "delivered": len([r for r in rows if r["status"] == "Delivered"]),
        "failed": len([r for r in rows if r["status"] == "Failed"]),
    }


@frappe.whitelist(methods=["POST"])
def shift_open():
    """Driver starts a shift. One open shift per driver; opening again returns the existing one."""
    drv = _driver_for_user()
    cur = frappe.db.get_value("Driver Shift", {"driver": drv, "status": "Open"}, "name")
    if cur:
        return {"shift": cur, "already_open": True}
    doc = frappe.get_doc({"doctype": "Driver Shift", "driver": drv, "status": "Open",
                          "start_time": now_datetime()}).insert(ignore_permissions=True)
    return {"shift": doc.name, "already_open": False}


@frappe.whitelist(methods=["POST"])
def shift_end():
    """Driver closes the open shift. Totals are stored on the record from the proofs linked to it."""
    drv = _driver_for_user()
    cur = frappe.db.get_value("Driver Shift", {"driver": drv, "status": "Open"}, "name")
    if not cur:
        frappe.throw(_("No open shift"))
    n = _shift_numbers(cur)
    doc = frappe.get_doc("Driver Shift", cur)
    doc.update({"status": "Closed", "end_time": now_datetime(), "cash_total": n["cash_total"],
                "delivered": n["delivered"], "failed": n["failed"]})
    doc.save(ignore_permissions=True)
    return {"shift": doc.name, **n, "start_time": str(doc.start_time), "end_time": str(doc.end_time)}


@frappe.whitelist()
def my_shift():
    drv = _driver_for_user()
    cur = frappe.db.get_value("Driver Shift", {"driver": drv, "status": "Open"}, ["name", "start_time"], as_dict=True)
    if not cur:
        return {"open": False}
    return {"open": True, "shift": cur.name, "start_time": str(cur.start_time), **_shift_numbers(cur.name)}


@frappe.whitelist()
def receipt_settings():
    """Receipt branding for the driver app: company name and logo from Masar Settings."""
    return {
        "company": frappe.db.get_single_value("Masar Settings", "company_name") or "Masar",
        "logo": frappe.db.get_single_value("Masar Settings", "receipt_logo") or "",
    }
