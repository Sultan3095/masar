"""API smoke test, run in CI: bench --site t.local execute fleet_track.fleet_track.tests.smoke.run
Raises on the first failed check."""
import json

import frappe
from frappe.utils import add_days, now_datetime

from fleet_track.fleet_track import api


def _ok(cond, msg):
    if not cond:
        raise AssertionError(msg)
    print("OK:", msg)


def _make_user(email, role, first):
    if not frappe.db.exists("User", email):
        frappe.get_doc({"doctype": "User", "email": email, "first_name": first, "send_welcome_email": 0,
                        "roles": [{"role": role}]}).insert(ignore_permissions=True)
    return email


def _make_trip(drv, dn):
    """A Delivery Trip with one stop. Inserted without ERPNext's vehicle/address checks: only the link matters here."""
    company = frappe.db.get_value("Company", {}, "name")
    cust = frappe.db.get_value("Delivery Note", dn, "customer")
    t = frappe.get_doc({"doctype": "Delivery Trip", "company": company, "driver": drv,
                        "departure_time": now_datetime(),
                        "delivery_stops": [{"customer": cust, "delivery_note": dn}]})
    t.flags.ignore_validate = True
    t.flags.ignore_mandatory = True
    t.flags.ignore_links = True
    t.insert(ignore_permissions=True)
    return t.name


def _make_driver():
    from fleet_track.install import ensure_roles
    ensure_roles()
    email = "driver.test@example.com"
    if not frappe.db.exists("User", email):
        frappe.get_doc({"doctype": "User", "email": email, "first_name": "Driver", "send_welcome_email": 0,
                        "roles": [{"role": "Fleet Driver"}]}).insert(ignore_permissions=True)
    emp = frappe.db.get_value("Employee", {"user_id": email})
    if not emp:
        company = frappe.db.get_value("Company", {}, "name")
        if not company:
            if not frappe.db.exists("Warehouse Type", "Transit"):
                frappe.get_doc({"doctype": "Warehouse Type", "name": "Transit"}).insert(ignore_permissions=True)
            frappe.get_doc({"doctype": "Company", "company_name": "Masar Test", "abbr": "MT",
                            "default_currency": "EGP", "country": "Egypt"}).insert(ignore_permissions=True)
            company = "Masar Test"
        if not frappe.db.exists("Gender", "Male"):
            frappe.get_doc({"doctype": "Gender", "gender": "Male"}).insert(ignore_permissions=True)
        emp = frappe.get_doc({"doctype": "Employee", "first_name": "Driver", "gender": "Male",
                              "date_of_birth": "1990-01-01", "date_of_joining": "2020-01-01",
                              "company": company, "user_id": email, "status": "Active"}).insert(ignore_permissions=True).name
    drv = frappe.db.get_value("Driver", {"employee": emp})
    if not drv:
        drv = frappe.get_doc({"doctype": "Driver", "full_name": "Test Driver", "employee": emp,
                              "status": "Active"}).insert(ignore_permissions=True).name
    return email, drv


def _ensure_egp(company):
    """Make the test site look like an Egyptian company: EGP everywhere.

    A fresh site has no setup wizard, so the site currency stays at Frappe's default (INR) and report
    table cells fall back to the rupee sign, while the EGP symbol from the currency fixture reads as a mix.
    Set the site currency and a plain EGP symbol so the desk, the forms and the reports all agree.
    """
    if not frappe.db.exists("Currency", "EGP"):
        frappe.get_doc({"doctype": "Currency", "currency_name": "EGP", "enabled": 1, "symbol": "EGP",
                        "fraction": "Piastre", "fraction_units": 100, "number_format": "#,###.##",
                        "smallest_currency_fraction_value": 0.01}).insert(ignore_permissions=True)
    frappe.db.set_value("Currency", "EGP", {"symbol": "EGP", "symbol_on_right": 0, "enabled": 1,
                                            "number_format": "#,###.##"})
    if frappe.db.exists("Currency", "USD"):
        frappe.db.set_value("Currency", "USD", {"symbol": "USD", "symbol_on_right": 0})
    frappe.db.set_single_value("System Settings", "currency", "EGP")
    frappe.db.set_default("currency", "EGP")
    frappe.clear_cache()


def _mk(doctype, name_field, name, **kw):
    if not frappe.db.exists(doctype, name):
        frappe.get_doc({"doctype": doctype, name_field: name, **kw}).insert(ignore_permissions=True)
    return name


def _make_delivery_note():
    company = frappe.db.get_value("Company", {}, "name")
    _mk("UOM", "uom_name", "Nos")
    _mk("Item Group", "item_group_name", "All Item Groups", is_group=1)
    _mk("Customer Group", "customer_group_name", "All Customer Groups", is_group=1)
    _mk("Territory", "territory_name", "All Territories", is_group=1)
    _mk("Item Group", "item_group_name", "Masar Items", parent_item_group="All Item Groups")
    _mk("Customer Group", "customer_group_name", "Masar Customers", parent_customer_group="All Customer Groups")
    _mk("Territory", "territory_name", "Masar Area", parent_territory="All Territories")
    cust = _mk("Customer", "customer_name", "Masar Test Customer",
               customer_group="Masar Customers", territory="Masar Area")
    item = _mk("Item", "item_code", "MASAR-TEST-ITEM", item_name="Masar test item",
               item_group="Masar Items", stock_uom="Nos", is_stock_item=0)
    year = str(frappe.utils.getdate().year)
    if not frappe.db.exists("Fiscal Year", year):
        frappe.get_doc({"doctype": "Fiscal Year", "year": year, "year_start_date": year + "-01-01",
                        "year_end_date": year + "-12-31"}).insert(ignore_permissions=True)
    cur = frappe.db.get_value("Company", company, "default_currency")
    if not frappe.db.exists("Price List", "Masar Test Price List"):
        frappe.get_doc({"doctype": "Price List", "price_list_name": "Masar Test Price List",
                        "currency": cur, "selling": 1, "enabled": 1}).insert(ignore_permissions=True)
    dn = frappe.get_doc({"doctype": "Delivery Note", "customer": cust, "company": company,
                         "currency": cur, "conversion_rate": 1, "selling_price_list": "Masar Test Price List",
                         "price_list_currency": cur, "plc_conversion_rate": 1,
                         "items": [{"item_code": item, "qty": 1, "rate": 100}]}).insert(ignore_permissions=True)
    return dn.name


def _sales_scenario(company):
    """Invoice 10,000 (4,500 paid), invoice 5,000 (1,000 credit note), invoice 2,000 unpaid, 700 advance."""
    from erpnext.accounts.doctype.payment_entry.payment_entry import get_payment_entry
    from erpnext.controllers.sales_and_purchase_return import make_return_doc

    def invoice(amount):
        cur = frappe.db.get_value("Company", company, "default_currency")
        d = frappe.get_doc({"doctype": "Sales Invoice", "customer": "Masar Test Customer", "company": company,
                            "currency": cur, "conversion_rate": 1, "selling_price_list": "Masar Test Price List",
                            "price_list_currency": cur, "plc_conversion_rate": 1,
                            "items": [{"item_code": "MASAR-TEST-ITEM", "qty": 1, "rate": amount}]})
        d.insert(ignore_permissions=True)
        d.submit()
        return d

    def pay(inv, amount):
        pe = get_payment_entry("Sales Invoice", inv.name, party_amount=amount)
        pe.reference_no = "T-" + inv.name
        pe.reference_date = frappe.utils.today()
        pe.insert(ignore_permissions=True)
        pe.submit()
        return pe

    i1, i2, i3 = invoice(10000), invoice(5000), invoice(2000)
    pay(i1, 4500)
    ret = make_return_doc("Sales Invoice", i2.name)
    ret.items[0].qty = -1
    ret.items[0].rate = 1000
    ret.insert(ignore_permissions=True)
    ret.submit()
    pe = frappe.get_doc({"doctype": "Payment Entry", "payment_type": "Receive", "party_type": "Customer",
                         "party": "Masar Test Customer", "company": company, "paid_amount": 700, "received_amount": 700,
                         "paid_to": frappe.db.get_value("Company", company, "default_cash_account") or
                         frappe.db.get_value("Account", {"company": company, "account_type": "Cash", "is_group": 0}, "name"),
                         "paid_from": frappe.db.get_value("Company", company, "default_receivable_account"),
                         "reference_no": "ADV-1", "reference_date": frappe.utils.today()})
    pe.insert(ignore_permissions=True)
    pe.submit()


def _multi_currency_test(company, email, drv):
    """USD invoice on a USD receivable account, company currency EGP: driver cash must become a correct draft."""
    from erpnext.stock.doctype.delivery_note.delivery_note import make_sales_invoice

    frappe.set_user("Administrator")
    cur = frappe.db.get_value("Company", company, "default_currency")
    if not frappe.db.exists("Currency", "USD"):
        frappe.get_doc({"doctype": "Currency", "currency_name": "USD", "enabled": 1}).insert(ignore_permissions=True)
    frappe.db.set_value("Currency", "USD", "enabled", 1)
    frappe.get_doc({"doctype": "Currency Exchange", "date": frappe.utils.today(), "from_currency": "USD",
                    "to_currency": cur, "exchange_rate": 50, "for_selling": 1, "for_buying": 1}).insert(ignore_permissions=True)
    rec = frappe.db.get_value("Company", company, "default_receivable_account")
    usd_acc = _mk("Account", "account_name", "Debtors USD", parent_account=frappe.db.get_value("Account", rec, "parent_account"),
                  company=company, account_type="Receivable", account_currency="USD", root_type="Asset")
    usd_acc = frappe.db.get_value("Account", {"account_name": "Debtors USD", "company": company}, "name")
    cust = "Masar USD Customer"
    if not frappe.db.exists("Customer", cust):
        frappe.get_doc({"doctype": "Customer", "customer_name": cust, "customer_group": "Masar Customers",
                        "territory": "Masar Area", "default_currency": "USD",
                        "accounts": [{"company": company, "account": usd_acc}]}).insert(ignore_permissions=True)
    if not frappe.db.exists("Price List", "Masar Test USD Price List"):
        frappe.get_doc({"doctype": "Price List", "price_list_name": "Masar Test USD Price List", "currency": "USD",
                        "selling": 1, "enabled": 1}).insert(ignore_permissions=True)
    dn = frappe.get_doc({"doctype": "Delivery Note", "customer": cust, "company": company, "currency": "USD",
                         "conversion_rate": 50, "selling_price_list": "Masar Test USD Price List",
                         "price_list_currency": "USD", "plc_conversion_rate": 1,
                         "items": [{"item_code": "MASAR-TEST-ITEM", "qty": 1, "rate": 100}]}).insert(ignore_permissions=True)
    dn.submit()
    si = make_sales_invoice(dn.name)
    si.insert(ignore_permissions=True)
    si.submit()
    _ok(si.currency == "USD" and round(si.outstanding_amount) == 100, "USD invoice 100 created on a USD receivable account")
    _make_trip(drv, dn.name)
    frappe.set_user(email)
    r = api.report_stop(dn.name, "Delivered", cash_collected=40)
    pe = frappe.get_doc("Payment Entry", r["payment_entry"])
    _ok(pe.docstatus == 0, "USD cash creates a draft, not submitted")
    _ok(pe.paid_from_account_currency == "USD" and round(pe.paid_amount, 2) == 40, "draft is 40 USD from the customer's USD account")
    _ok(round(pe.source_exchange_rate, 2) == 50 and round(pe.received_amount, 2) == 2000, "draft converts at 50: received 2,000 in company currency")
    _ok(len(pe.references) == 1 and pe.references[0].reference_name == si.name and round(pe.references[0].allocated_amount, 2) == 40,
        "draft references the USD invoice for 40")
    frappe.set_user("Administrator")


def _ensure_party_types():
    # a fresh CI site never ran the setup wizard, which normally creates these
    for pt, typ in (("Customer", "Receivable"), ("Supplier", "Payable")):
        if not frappe.db.exists("Party Type", pt):
            frappe.get_doc({"doctype": "Party Type", "party_type": pt, "account_type": typ}).insert(ignore_permissions=True)


def run():
    frappe.set_user("Administrator")
    _ensure_party_types()
    email, drv = _make_driver()
    _ensure_egp(frappe.db.get_value("Company", {}, "name"))
    from frappe.utils import fmt_money
    _ok(frappe.db.get_value("Company", {}, "default_currency") == "EGP", "company currency is EGP")
    _ok(frappe.db.get_single_value("System Settings", "currency") == "EGP", "site currency is EGP")
    _ok(fmt_money(1234.5, currency="EGP") == "EGP 1,234.50",
        "amounts format as EGP 1,234.50 (got %r)" % fmt_money(1234.5, currency="EGP"))
    frappe.set_user(email)

    _ok(api.my_trips() == [], "my_trips returns an empty list for a driver without trips")

    now = now_datetime()
    pts = [
        {"recorded_at": str(add_days(now, 0)), "latitude": 30.05, "longitude": 31.25, "speed_mps": 5, "battery_pct": 80},
        {"recorded_at": str(now.replace(microsecond=0)), "latitude": 30.06, "longitude": 31.26, "speed_mps": 0, "battery_pct": 79},
    ]
    r = api.push_locations(json.dumps(pts))
    _ok(r["received"] == 2 and r["saved"] >= 1, "push_locations saves points")
    r2 = api.push_locations(json.dumps(pts))
    _ok(r2["saved"] == 0, "push_locations is idempotent (duplicates skipped)")

    try:
        api.report_stop("DN-NOPE", "Bogus")
        _ok(False, "report_stop rejects invalid status")
    except frappe.ValidationError:
        _ok(True, "report_stop rejects invalid status")
    try:
        api.report_stop("DN-NOPE", "Failed")
        _ok(False, "report_stop requires a failure reason")
    except frappe.ValidationError:
        _ok(True, "report_stop requires a failure reason")

    frappe.set_user("Administrator")
    dn = _make_delivery_note()
    trip = _make_trip(drv, dn)
    other_dn = _make_delivery_note()
    frappe.set_user(email)
    try:
        api.report_stop(other_dn, "Arrived")
        _ok(False, "driver cannot report a Delivery Note that is not on their trip")
    except frappe.PermissionError:
        _ok(True, "driver cannot report a Delivery Note that is not on their trip")
    r = api.report_stop(dn, "Arrived", latitude=30.05, longitude=31.25)
    _ok(bool(r.get("proof")), "report_stop Arrived creates a proof")
    frappe.set_user("Administrator")
    company = frappe.db.get_value("Company", {}, "name")
    # A fresh site has no Cash mode of payment: the proof must still save, with a warning and no Payment Entry.
    cash_acc = frappe.db.get_value("Company", company, "default_cash_account") or \
        frappe.db.get_value("Account", {"company": company, "account_type": "Cash", "is_group": 0}, "name")
    if frappe.db.exists("Mode of Payment", "Cash"):
        frappe.delete_doc("Mode of Payment", "Cash", force=1)
    frappe.set_user(email)
    sh = api.shift_open()
    _ok(bool(sh["shift"]) and api.shift_open()["already_open"], "shift_open creates a shift and is not duplicated")
    r0 = api.report_stop(dn, "Delivered", cash_collected=50)
    _ok(bool(r0.get("proof")) and not r0.get("payment_entry") and r0.get("payment_warning"),
        "missing Cash mode of payment: proof saved, no Payment Entry, warning returned")
    frappe.set_user("Administrator")
    if cash_acc:
        frappe.db.set_value("Company", company, "default_cash_account", cash_acc)
    frappe.get_doc({"doctype": "Mode of Payment", "mode_of_payment": "Cash", "type": "Cash",
                    "accounts": [{"company": company, "default_account": cash_acc}]}).insert(ignore_permissions=True)
    frappe.set_user(email)
    r = api.report_stop(dn, "Delivered", latitude=30.05, longitude=31.25, cash_collected=100)
    proof = r["proof"]
    pe = r.get("payment_entry")
    _ok(bool(pe) and frappe.db.get_value("Payment Entry", pe, "docstatus") == 0, "cash creates a DRAFT Payment Entry (not submitted)")
    _ok(frappe.db.get_value("Delivery Proof", proof, "payment_entry") == pe, "proof links the Payment Entry")
    _ok(frappe.db.get_value("Delivery Proof", proof, "shift") == sh["shift"], "proof is linked to the open shift")
    ms = api.my_shift()
    _ok(ms["open"] and round(ms["cash_total"]) == 150, "my_shift reports the running cash total")
    closed = api.shift_end()
    _ok(round(closed["cash_total"]) == 150 and closed["delivered"] == 2, "shift_end stores totals on the shift")
    _ok(not api.my_shift()["open"], "no open shift after closing")
    r_ns = api.report_stop(dn, "Delivered", cash_collected=25)
    _ok(frappe.db.get_value("Delivery Proof", r_ns["proof"], "shift") in (None, ""), "proof after closing has no shift")
    rem = frappe.db.get_value("Payment Entry", pe, "remarks") or ""
    _ok(dn in rem and proof in rem and frappe.db.get_value("Payment Entry", pe, "paid_amount") == 100,
        "draft Payment Entry carries delivery note, proof and amount: remarks=%r paid=%r" % (rem, frappe.db.get_value("Payment Entry", pe, ["paid_amount", "received_amount", "reference_no"])))
    _ok(frappe.db.get_value("Delivery Proof", proof, "status") == "Delivered", "report_stop Delivered saved")
    png = ("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGD4DwABBAEAfbLI3wAAAABJRU5ErkJggg==")
    a = api.attach_proof(proof, "photo", "p.png", png)
    _ok(bool(a.get("file_url")), "attach_proof stores a photo")
    _ok(a["file_url"] in (frappe.db.get_value("Payment Entry", pe, "remarks") or ""), "photo link added to the draft Payment Entry")
    _ok(frappe.db.get_value("Delivery Proof", proof, "photo") == a["file_url"], "proof links the photo")
    api.attach_proof(proof, "signature", "s.png", png)
    try:
        api.attach_proof(proof, "other", "x.png", png)
        _ok(False, "attach_proof rejects invalid kind")
    except frappe.ValidationError:
        _ok(True, "attach_proof rejects invalid kind")
    r = api.report_stop(dn, "Failed", failure_reason="Customer absent")
    _ok(frappe.db.get_value("Delivery Proof", r["proof"], "failure_reason") == "Customer absent", "report_stop Failed saved reason")

    frappe.set_user("Administrator")
    t = frappe.utils.today()
    sc = api.shift_close(t, t)
    _ok(round(sc["grand_total"]) == 175, "shift_close totals the delivered cash (150 in shift + 25 without shift)")
    by = {x["shift"]: x for x in sc["rows"]}
    _ok(sh["shift"] in by and round(by[sh["shift"]]["cash"]) == 150 and by[sh["shift"]]["shift_status"] == "Closed",
        "default view lists the closed shift with its 150 total")
    c0 = by[sh["shift"]]
    _ok(c0["customer"] == "Masar Test Customer" and pe in c0["payment_entries"], "per-customer breakdown lists the draft Payment Entry")
    _ok("Draft" in c0["entry_status"] and "without Payment Entry" in c0["entry_status"], "draft status and missing-entry flag shown")
    _ok("No shift" in by and round(by["No shift"]["cash"]) == 25, "cash outside a shift goes to the No shift bucket")
    for gb, expect_rows in (("Shift", 2), ("Day", 1), ("Driver", 1), ("Customer", 1), ("Driver & Customer", 1)):
        x = api.shift_close(t, t, group_by=gb)
        _ok(len(x["rows"]) == expect_rows and round(x["grand_total"]) == 175, "group by " + gb + " gives " + str(expect_rows) + " row(s), total 175")
    _ok(round(api.shift_close(t, t, shift=sh["shift"])["grand_total"]) == 150, "shift filter narrows to that shift")
    _ok(api.shift_close("2000-01-01", "2000-01-02")["rows"] == [], "date filter excludes other days")
    _ok(round(api.shift_close(t, t, customer="Masar Test Customer", driver=drv)["grand_total"]) == 175, "customer and driver filters work")
    live = api.live_positions()
    _ok(any(x["driver"] == drv for x in live), "live_positions includes the driver")
    _ok(all("state" in x for x in live), "live_positions computes a state")
    trk = api.trip_track("NO-TRIP")
    _ok(trk == [], "trip_track returns empty for an unknown trip")
    k = api.kpis()
    _ok(k["drivers_total"] >= 1 and "cash_collected" in k, "kpis returns numbers")
    _ok(isinstance(api.alerts(), list), "alerts returns a list")
    _ok(frappe.db.exists("Page", "masar-live-map") is not None, "live map page is installed")
    from fleet_track.fleet_track.report.sales_vs_collected.sales_vs_collected import execute as svc
    from fleet_track.fleet_track.report.lease_liability_schedule.lease_liability_schedule import execute as lease
    company = frappe.db.get_value("Company", {}, "name")
    _sales_scenario(company)
    cust = "Masar Test Customer"
    base = {"company": company, "from_date": "2020-01-01", "to_date": "2030-12-31", "customer": cust}
    cols, rows, _m, _c, _s = svc({**base, "group_by": "Invoice"})
    byamt = {round(r["sold"]): r for r in rows}
    a, b, c = byamt[10000], byamt[5000], byamt[2000]
    _ok(round(a["collected"]) == 4500 and round(a["outstanding"]) == 5500 and a["status"] == "Partly Paid",
        "invoice 10,000 with 4,500 payment: collected 4,500, outstanding 5,500, partly paid")
    _ok(round(b["deductions"]) == 1000 and round(b["outstanding"]) == 4000, "credit note shows as deduction, outstanding reduced: %r" % ({k: b[k] for k in ("sold", "deductions", "collected", "outstanding", "other")},))
    _ok(c["status"] == "Unpaid" and round(c["collected"]) == 0, "untouched invoice is unpaid")
    for r in rows:
        _ok(abs(r["sold"] - r["deductions"] - r["collected"] - r["other"] - r["outstanding"]) < 0.01, "columns add up for " + r["invoice"])
    tr = api.invoice_trace(frappe.db.get_value("Sales Invoice", {"customer": cust, "base_grand_total": 10000}))
    _ok(len(tr["payments"]) == 1 and round(tr["payments"][0]["allocated_amount"]) == 4500, "invoice_trace lists the 4,500 payment")
    _ok(tr["deliveries"] == [] and tr["drivers"] == [], "invoice_trace handles an invoice with no delivery note")
    ep = api.sales_vs_collected("2020-01-01", "2030-12-31", "Invoice", customer=cust)
    _ok(round(ep["total_sold"]) == 17000 and round(ep["total_collected"]) == 4500 and len(ep["rows"]) == 3,
        "sales_vs_collected endpoint totals match the report")
    cols, rows, _m, _c, _s = svc({**base, "group_by": "Customer"})
    t = rows[0]
    _ok(round(t["sold"]) == 17000 and round(t["collected"]) == 4500, "customer totals sold 17,000 and collected 4,500")
    _ok(round(t["advances"]) == 700, "unallocated advance 700 is shown")
    cols, rows, _m, _c, _s = svc({**base, "group_by": "Customer", "driver": drv})
    _ok(isinstance(rows, list), "driver filter runs")
    cols, rows, msg = lease({"payment": 1000, "periods": 36, "payments_per_year": "12", "annual_rate": 12,
                             "start_date": "2026-01-01", "initial_direct_costs": 500, "incentives": 200})
    _ok(len(rows) == 36 and abs(rows[-1]["closing"]) < 0.01 and abs(rows[-1]["rou_nbv"]) < 0.01,
        "lease schedule ends at zero liability and zero ROU")
    _ok(abs(rows[0]["opening"] - 30107.51) < 0.01, "lease initial liability matches annuity formula")
    api.archive_old_logs()
    _ok(True, "archive_old_logs runs")
    dash = api.dashboard()
    _ok(round(dash["kpis"]["sold"]) == 17000, "dashboard KPI sold = 17,000")
    _ok(round(dash["kpis"]["collected"]) >= 4500 + 700 - 1, "dashboard KPI collected counts submitted payments (4,500 + 700 advance)")
    _ok(round(sum(dash["aging"]["outstanding"])) == round(dash["kpis"]["outstanding"]), "aging buckets add up to outstanding")
    _ok(round(sum(dash["trend"]["sold"])) == 17000 and round(sum(dash["trend"]["collected"])) == round(dash["kpis"]["collected"]), "trend adds up to KPI totals")
    _ok(round(sum(dash["by_driver"]["cash"])) == 175, "cash by driver adds up (175)")
    _ok(round(dash["by_customer"]["sold"][0]) == 17000, "top customers lists the test customer with 17,000")
    _ok(round(dash["kpis"]["draft_cash"]) == 125, "driver cash waiting review = 125 (draft Payment Entries)")
    cols, rows, _m, chart, summ = svc({"company": company, "from_date": "2020-01-01", "to_date": "2030-12-31", "customer": cust})
    _ok(len(summ) == 4 and round(summ[0]["value"]) == 17000 and round(summ[1]["value"]) == 4500, "report summary cards show sold 17,000 and collected 4,500")
    _ok(chart and chart["data"]["labels"], "report has a chart")
    _multi_currency_test(company, email, drv)
        # ---- retry safety: the same client_ref never makes a second proof (offline queue, dropped connection)
    frappe.set_user(email)
    a1 = api.report_stop(dn, "Arrived", client_ref="ref-retry-1")
    a2 = api.report_stop(dn, "Arrived", client_ref="ref-retry-1")
    _ok(a1["proof"] == a2["proof"] and a2.get("duplicate")
        and frappe.db.count("Delivery Proof", {"client_ref": "ref-retry-1"}) == 1, "report_stop retry with the same client_ref creates one proof")
    # ---- roles: a real driver has only the Fleet Driver role
    frappe.set_user("Administrator")
    mgr = _make_user("manager.test@example.com", "Fleet Manager", "Manager")
    acc = _make_user("accountant.test@example.com", "Accounts User", "Accountant")
    frappe.set_user(email)
    me = api.whoami()
    _ok(me["is_driver"] and not me["is_manager"] and not me["can_see_reports"], "whoami: driver sees driver screens only")
    for fn, args in (("live_positions", ()), ("kpis", ()), ("alerts", ()), ("sales_vs_collected", ("2020-01-01", "2030-12-31")),
                     ("shift_close", ("2020-01-01", "2030-12-31")), ("dashboard", ()), ("team_today", ()), ("routes_visits", ())):
        try:
            getattr(api, fn)(*args)
            _ok(False, "driver is refused " + fn)
        except frappe.PermissionError:
            _ok(True, "driver is refused " + fn)
    try:
        api.attach_proof(frappe.db.get_value("Delivery Proof", {"driver": drv}, "name"), "photo", "x.png", "AAAA")
        _ok(True, "driver may attach to their own proof")
    except frappe.PermissionError:
        _ok(False, "driver may attach to their own proof")
    frappe.set_user(mgr)
    me = api.whoami()
    _ok(me["is_manager"] and me["can_see_reports"] and not me["is_driver"], "whoami: manager sees manager screens")
    api.live_positions(); api.kpis(); api.alerts()
    _ok(True, "manager can use live map, KPIs and alerts")
    team = api.team_today()
    trow = [r for r in team if r["driver"] == drv]
    _ok(len(trow) == 1, "team_today lists the test driver")
    t0 = trow[0]
    proofs_today = frappe.get_all("Delivery Proof", filters={"driver": drv, "creation": [">=", frappe.utils.today()]},
                                  fields=["status", "cash_collected"])
    exp_del = len([p for p in proofs_today if p["status"] == "Delivered"])
    exp_cash = sum((p["cash_collected"] or 0) for p in proofs_today if p["status"] == "Delivered")
    exp_fail = len([p for p in proofs_today if p["status"] == "Failed"])
    _ok(t0["delivered"] == exp_del and round(t0["cash"]) == round(exp_cash) and t0["failed"] == exp_fail,
        "team_today counts match the driver's proofs (delivered %s, failed %s, cash %s)" % (exp_del, exp_fail, round(exp_cash)))
    _ok(t0["shift_status"] == "Closed" and t0["shift"], "team_today shows the closed shift")
    _ok(t0["state"] in ("moving", "stopped", "offline") and t0["last_seen"], "team_today has a live state for a driver with points today")
    _ok(t0["planned"] >= 2, "team_today counts the planned stops on today's trips")
    rv = api.routes_visits()
    rrow = [r for r in rv if r["driver"] == drv]
    _ok(len(rrow) == 1, "routes_visits lists the test driver")
    r0 = rrow[0]
    _ok(len(r0["points"]) >= 2, "routes_visits returns the driver's GPS points in order")
    _ok(len(r0["visits"]) == len(proofs_today), "routes_visits returns every proof of the day as a visit")
    _ok(all(v["customer_name"] for v in r0["visits"]), "routes_visits visits carry the customer name")
    _ok(r0["distance_km"] > 0, "routes_visits computes the distance driven (km)")
    _ok(api.routes_visits("2000-01-01") == [], "routes_visits for a day with nothing is empty")
    _ok(all(v["status"] in ("Arrived", "Delivered", "Failed") for v in r0["visits"]), "routes_visits visit statuses are valid")
    try:
        api.my_trips()
        _ok(False, "manager without a Driver record gets no driver trips")
    except frappe.PermissionError:
        _ok(True, "manager without a Driver record gets no driver trips")
    frappe.set_user(acc)
    me = api.whoami()
    _ok(me["is_accountant"] and me["can_see_reports"] and not me["is_manager"], "whoami: accountant sees reports")
    api.sales_vs_collected("2020-01-01", "2030-12-31"); api.shift_close("2020-01-01", "2030-12-31")
    _ok(True, "accountant can open Sales vs Collected and Shift Close")
    for fn in ("live_positions", "kpis", "team_today", "routes_visits"):
        try:
            getattr(api, fn)()
            _ok(False, "accountant is refused " + fn)
        except frappe.PermissionError:
            _ok(True, "accountant is refused " + fn)
    frappe.set_user("Administrator")
    # ---- statements, party balances, monthly summary, daily driver collection
    from erpnext.accounts.utils import get_balance_on
    from fleet_track.fleet_track.report.party_statement.party_statement import get_rows
    from fleet_track.fleet_track.report.customers_and_suppliers.customers_and_suppliers import execute as pbal
    from fleet_track.fleet_track.report.monthly_revenue_and_collection.monthly_revenue_and_collection import execute as monthly
    from fleet_track.fleet_track.report.driver_shift_close.driver_shift_close import get_data as dsc

    co2 = frappe.db.get_value("Company", {}, "name")
    rows, opening, closing = get_rows("Customer", "Masar Test Customer", co2, "2020-01-01", "2030-12-31")
    ledger = get_balance_on(party_type="Customer", party="Masar Test Customer", company=co2, date="2030-12-31")
    _ok(round(closing, 2) == round(ledger, 2), "customer statement closing equals ERPNext's own ledger balance (%s)" % round(closing, 2))
    _ok(rows[0]["voucher_no"] == "Opening balance" and rows[-1]["voucher_no"] == "Closing balance" and opening == 0,
        "customer statement has opening and closing rows, opening 0 from 2020")
    run_bal = rows[0]["balance"]
    for r in rows[1:-1]:
        run_bal += r["debit"] - r["credit"]
    _ok(round(run_bal, 2) == round(closing, 2), "customer statement running balance adds up")
    r2, op2, cl2 = get_rows("Customer", "Masar Test Customer", co2, "2031-01-01", "2031-12-31")
    _ok(round(op2, 2) == round(closing, 2) and len(r2) == 2, "statement for a later period opens with the earlier closing balance")
    srows, _o, scl = get_rows("Supplier", "Nobody", co2, "2020-01-01", "2030-12-31")
    _ok(len(srows) == 2 and scl == 0, "supplier statement for a party with no postings is just opening and closing")
    _c, prow, _m, _ch, psum = pbal({"company": co2, "party_type": "Customer", "to_date": "2030-12-31"})
    me = [r for r in prow if r["party"] == "Masar Test Customer"][0]
    _ok(round(me["balance"], 2) == round(ledger, 2), "Customers and Suppliers shows the same balance as the ledger")
    pbal({"company": co2, "party_type": "Supplier", "to_date": "2030-12-31"})
    _ok(True, "Customers and Suppliers opens for suppliers")
    _c, mrows, _m, mchart, msum = monthly({"company": co2, "from_date": "2020-01-01", "to_date": "2030-12-31"})
    tn = sum(r["net_sales"] for r in mrows); tc = sum(r["collected"] for r in mrows)
    _ok(round(tn) == 21000 and round(tc) == 5200, "monthly summary: net sales 21,000 (22,000 less 1,000 credit note), collected 5,200 (4,500 + 700 advance): got %s / %s" % (tn, tc))
    _ok(bool(mchart) and bool(msum), "monthly summary has a chart and summary cards")
    dd = dsc("2020-01-01", "2030-12-31", None, None, None, "Day & Driver")
    _ok(len(dd) == 1 and dd[0]["day"] and dd[0]["driver"], "daily driver collection: one row per day and driver")
    _ok(round(dd[0]["cash"]) == sum(round(x["cash"]) for x in dsc("2020-01-01", "2030-12-31", None, None, None, "Driver")),
        "daily driver collection total equals the per-driver total")
    # ---- overdue debts: invoices by days late, in aging buckets
    from fleet_track.fleet_track.report.overdue_debts.overdue_debts import get_data as overdue
    today = frappe.utils.today()
    od = overdue(co2, frappe.utils.add_days(today, 10), None, "Invoice", 1)
    _ok(round(sum(r["outstanding"] for r in od)) == 16500 and all(r["b1"] == r["outstanding"] for r in od),
        "overdue debts 10 days on: 16,500 outstanding, all in the 1-30 bucket: got %s" % round(sum(r["outstanding"] for r in od)))
    od2 = overdue(co2, frappe.utils.add_days(today, 100), None, "Invoice", 1)
    _ok(round(sum(r["b4"] for r in od2)) == 16500, "overdue debts 100 days on: all in the 91+ bucket")
    od3 = overdue(co2, frappe.utils.add_days(today, 45), None, "Customer", 1)
    _ok(len(od3) == 2 and round(sum(r["b2"] for r in od3)) == 16500 and sum(r["invoices"] for r in od3) == len(od),
        "overdue debts by customer: 2 customers, 31-60 bucket, invoice count matches")
    _ok(overdue(co2, today, None, "Invoice", 1) == [], "nothing is overdue on the due date itself")
    _ok(round(od[0]["outstanding"]) > 0 and od[0]["days_late"] >= 10, "oldest overdue invoice comes first with its days late")

    # ---- item cost by cost center, project and accounting dimension (purchase invoice items)
    from fleet_track.fleet_track.report.item_cost_breakdown.item_cost_breakdown import get_data as icost
    pi_name = None
    try:
        frappe.set_user("Administrator")
        _mk("Supplier Group", "supplier_group_name", "All Supplier Groups", is_group=1)
        _mk("Supplier Group", "supplier_group_name", "Masar Suppliers", is_group=0,
            parent_supplier_group="All Supplier Groups")
        sup = _mk("Supplier", "supplier_name", "Masar Test Supplier", supplier_group="Masar Suppliers")
        try:
            proj = frappe.db.exists("Project", {"project_name": "Masar Test Project"})
            if not proj:
                proj = frappe.get_doc({"doctype": "Project", "project_name": "Masar Test Project",
                                       "company": co2}).insert(ignore_permissions=True).name
        except Exception:
            print("NOTE: no test Project:", frappe.get_traceback()[-300:])
            proj = None
        cc2 = frappe.db.get_value("Cost Center", {"cost_center_name": "Masar Fleet CC", "company": co2}, "name")
        if not cc2:
            try:
                root_cc = frappe.db.get_value("Cost Center", {"company": co2, "is_group": 1}, "name")
                if not root_cc:
                    root_cc = frappe.get_doc({"doctype": "Cost Center", "cost_center_name": co2, "company": co2,
                                              "is_group": 1}).insert(ignore_permissions=True).name
                cc2 = frappe.get_doc({"doctype": "Cost Center", "cost_center_name": "Masar Fleet CC", "company": co2,
                                      "is_group": 0, "parent_cost_center": root_cc}).insert(ignore_permissions=True).name
            except Exception:
                print("NOTE: no test Cost Center:", frappe.get_traceback()[-300:])
                cc2 = frappe.db.get_value("Cost Center", {"company": co2, "is_group": 0}, "name")
        exp = frappe.db.get_value("Account", {"company": co2, "account_type": "Expense Account", "is_group": 0}, "name") or \
            frappe.db.get_value("Account", {"company": co2, "root_type": "Expense", "is_group": 0}, "name")
        row = {"item_code": "MASAR-TEST-ITEM", "qty": 2, "rate": 300, "expense_account": exp, "cost_center": cc2}
        if proj:
            row["project"] = proj
        pi = frappe.get_doc({"doctype": "Purchase Invoice", "supplier": sup, "company": co2, "bill_no": "T1",
                             "bill_date": frappe.utils.today(), "items": [row]}).insert(ignore_permissions=True)
        pi.submit()
        pi_name = pi.name
    except Exception:
        print("NOTE: could not create a test Purchase Invoice:", frappe.get_traceback()[-400:])
    if pi_name:
        base = {"company": co2, "from_date": "2020-01-01", "to_date": "2030-12-31", "cost_basis": "Purchase Cost"}
        rows_i, _k, _d = icost({**base, "group_by": "Item"})
        _ok(len(rows_i) == 1 and round(rows_i[0]["cost"]) == 600 and round(rows_i[0]["qty"]) == 2, "item cost: 2 x 300 = 600 net")
        if cc2:
            rows_c, _k, _d = icost({**base, "group_by": "Cost Center", "cost_center": cc2})
            _ok(len(rows_c) == 1 and round(rows_c[0]["cost"]) == 600, "item cost filtered to one cost center")
        else:
            _ok(True, "item cost: no cost center exists on the site, so the cost center filter is NOT proven")
        if proj:
            rows_p, _k, _d = icost({**base, "group_by": "Project", "project": proj})
            _ok(len(rows_p) == 1 and round(rows_p[0]["cost"]) == 600, "item cost filtered to one project")
        else:
            _ok(True, "item cost: no project could be created, so the project filter is NOT proven")
        rows_x, _k, _d = icost({**base, "group_by": "Cost Center", "cost_center": "No such cost center"})
        _ok(rows_x == [], "item cost for another cost center is empty")
        # COGS is the default basis: it must run on the real tables, and purchase invoices must not feed it
        rows_g, _k, _d = icost({"company": co2, "from_date": "2020-01-01", "to_date": "2030-12-31", "group_by": "Item"})
        _ok(isinstance(rows_g, list) and all(round(r["cost"]) != 600 or r["item_code"] != rows_i[0]["item_code"] for r in rows_g),
            "item cost COGS (default basis) runs on the real tables and does not read purchase invoices")
    else:
        _ok(len(icost({"company": co2, "from_date": "2020-01-01", "to_date": "2030-12-31", "group_by": "Item", "cost_basis": "Purchase Cost"})[0]) == 0,
            "item cost report runs (no purchase invoice could be created in the test, so its numbers are NOT proven)")

    # ---- geofence: a visit is recorded only at the customer (within the Masar Settings radius)
    frappe.set_user("Administrator")
    dn2 = _make_delivery_note()
    t2 = _make_trip(drv, dn2)
    frappe.db.set_value("Delivery Stop", {"parent": t2, "delivery_note": dn2}, "lat", 30.05)
    frappe.db.set_value("Delivery Stop", {"parent": t2, "delivery_note": dn2}, "lng", 31.25)
    frappe.set_user(email)
    try:
        api.report_stop(dn2, "Arrived", latitude=31.0, longitude=30.0)
        _ok(False, "report far from the customer is refused")
    except frappe.ValidationError:
        _ok(True, "report far from the customer is refused")
    try:
        api.report_stop(dn2, "Arrived")
        _ok(False, "report without GPS on a located stop is refused")
    except frappe.ValidationError:
        _ok(True, "report without GPS on a located stop is refused")
    frappe.set_user("Administrator")
    frappe.db.set_single_value("Masar Settings", "max_visit_distance_m", 50)
    frappe.set_user(email)
    try:
        api.report_stop(dn2, "Arrived", latitude=30.0505, longitude=31.2505)
        _ok(False, "report ~70 m away is refused when the radius is 50 m")
    except frappe.ValidationError:
        _ok(True, "report ~70 m away is refused when the radius is 50 m")
    frappe.set_user("Administrator")
    frappe.db.set_single_value("Masar Settings", "max_visit_distance_m", 100)
    frappe.set_user(email)
    rg = api.report_stop(dn2, "Arrived", latitude=30.0505, longitude=31.2505)
    pv = frappe.db.get_value("Delivery Proof", rg["proof"], ["geo_verified", "distance_m"], as_dict=True)
    _ok(pv.geo_verified == 1 and pv.distance_m < 100, "report at the customer is saved geo-verified with its distance (got %r m)" % pv.distance_m)
    # a stop without saved coordinates stays allowed, unverified (already covered by the earlier reports)
    _ok(frappe.db.get_value("Delivery Proof", proof, "geo_verified") in (0, None), "stop without coordinates records unverified")

    # ---- signature lands on the Sales Invoice too
    frappe.set_user("Administrator")
    from erpnext.stock.doctype.delivery_note.delivery_note import make_sales_invoice as _make_si
    dn_doc = frappe.get_doc("Delivery Note", dn)
    if dn_doc.docstatus == 0:
        dn_doc.submit()
    si_main = _make_si(dn)
    si_main.insert(ignore_permissions=True)
    si_main.submit()
    frappe.set_user(email)
    asig = api.attach_proof(proof, "signature", "sig.png", png)
    _ok(si_main.name in (asig.get("invoices") or []), "signature attach reports the linked invoice")
    _ok(frappe.db.exists("File", {"attached_to_doctype": "Sales Invoice", "attached_to_name": si_main.name,
                                  "file_name": "sig.png"}), "signature file is attached to the Sales Invoice")

    # ---- receipt branding: company name + logo from Masar Settings reach the app
    frappe.set_user("Administrator")
    frappe.db.set_single_value("Masar Settings", "company_name", "Masar Test Co")
    frappe.db.set_single_value("Masar Settings", "receipt_logo", "/files/test-logo.png")
    frappe.set_user(email)
    rs = api.receipt_settings()
    _ok(rs["company"] == "Masar Test Co" and rs["logo"] == "/files/test-logo.png",
        "receipt settings return the company name and logo")
    frappe.set_user("Administrator")
    frappe.db.set_single_value("Masar Settings", "company_name", "")
    frappe.db.set_single_value("Masar Settings", "receipt_logo", "")

    # ---- driver efficiency: visits, distance, sales per visit and per km
    frappe.set_user("Administrator")
    from fleet_track.fleet_track.report.driver_efficiency.driver_efficiency import get_data as eff
    er = [r for r in eff("2020-01-01", "2030-12-31") if r["driver"] == drv][0]
    all_proofs = frappe.get_all("Delivery Proof", filters={"driver": drv, "creation": [">=", "2020-01-01"]}, fields=["status"])
    _ok(er["visits"] == len(all_proofs), "efficiency counts every visit of the day (%s)" % er["visits"])
    _ok(er["delivered"] == len([x for x in all_proofs if x["status"] == "Delivered"])
        and er["failed"] == len([x for x in all_proofs if x["status"] == "Failed"]),
        "efficiency delivered/failed match the proofs")
    _ok(er["distance_km"] > 0, "efficiency computes the distance driven")
    _ok(er["sold"] >= 100, "efficiency sums the invoiced amounts of delivered notes (got %s)" % er["sold"])
    _ok(round(er["sales_per_visit"], 2) == round(er["sold"] / er["delivered"], 2), "sales per visit = sold / delivered")
    _ok(round(er["sales_per_km"], 2) == round(er["sold"] / er["distance_km"], 2), "sales per km = sold / km")
    eff_d = eff("2020-01-01", "2030-12-31", driver=drv)
    _ok(len(eff_d) == 1 and eff_d[0]["driver"] == drv, "efficiency driver filter narrows to one driver")

    # ---- the three reports must also open through ERPNext's own report loader (the way the desk opens them)
    from frappe.desk.query_report import run as run_report
    co = frappe.db.get_value("Company", {}, "name")
    for rname, flt in (
        ("Sales vs Collected", {"company": co, "from_date": "2020-01-01", "to_date": "2030-12-31", "group_by": "Customer"}),
        ("Driver Shift Close", {"from_date": "2020-01-01", "to_date": "2030-12-31", "group_by": "Shift & Customer"}),
        ("Customer Statement", {"company": co, "party": "Masar Test Customer", "from_date": "2020-01-01", "to_date": "2030-12-31"}),
        ("Supplier Statement", {"company": co, "party": "Masar Test Customer", "from_date": "2020-01-01", "to_date": "2030-12-31"}),
        ("Customers and Suppliers", {"company": co, "party_type": "Customer", "to_date": "2030-12-31"}),
        ("Monthly Revenue and Collection", {"company": co, "from_date": "2020-01-01", "to_date": "2030-12-31"}),
        ("Overdue Debts", {"company": co, "as_of": "2030-12-31"}),
        ("Item Cost Breakdown", {"company": co, "from_date": "2020-01-01", "to_date": "2030-12-31"}),
        ("Driver Efficiency", {"from_date": "2020-01-01", "to_date": "2030-12-31"}),
        ("Lease Liability Schedule", {"payment": 1000, "periods": 36, "payments_per_year": "12", "annual_rate": 12, "start_date": "2026-01-01"}),
    ):
        res = run_report(rname, filters=flt)
        _ok(isinstance(res, dict) and "result" in res, "desk report loader opens " + rname)

    # ---- Arabic: ERPNext must load the app's ar.csv (report names, labels, notes)
    from frappe.translate import get_all_translations
    ar = get_all_translations("ar")
    _ok(ar.get("Overdue Debts") == "الديون المتأخرة" and ar.get("Customer Statement") == "كشف حساب عميل",
        "Arabic translation file is loaded by ERPNext (report names)")
    _ok(ar.get("Company currency ({0}). From the General Ledger.", "").startswith("عملة الشركة"),
        "Arabic translation file covers the report notes")
    print("ALL API CHECKS PASSED")
