"""Cash drivers collected, cut any way you like, with the Payment Entries it relates to.

Source: Delivery Proofs with status Delivered and cash. Shifts are Driver Shift records (opened and
closed by drivers in the app). Proofs recorded while the driver had no open shift show as "No shift".
Date filters use the time the proof was recorded.
Group by: Shift & Customer (default), Shift, Day, Driver, Customer, Driver & Customer, Day & Driver (the daily driver collection).
"""
import frappe
from frappe import _

STATUS = {0: "Draft", 1: "Submitted", 2: "Cancelled"}
GROUPS = {
    "Shift & Customer": ("shift", "customer"),
    "Shift": ("shift",),
    "Day": ("day",),
    "Driver": ("driver",),
    "Customer": ("customer",),
    "Driver & Customer": ("driver", "customer"),
    "Day & Driver": ("day", "driver"),
}


def get_data(from_date, to_date, driver=None, customer=None, shift=None, group_by="Shift & Customer"):
    keys = GROUPS.get(group_by or "Shift & Customer")
    if not keys:
        frappe.throw(_("Unknown Group By"))
    conds = ["dp.status = 'Delivered'", "dp.cash_collected > 0", "DATE(dp.creation) BETWEEN %(f)s AND %(t)s"]
    params = {"f": from_date, "t": to_date, "d": driver, "c": customer, "s": shift}
    if driver:
        conds.append("dp.driver = %(d)s")
    if customer:
        conds.append("dn.customer = %(c)s")
    if shift:
        conds.append("dp.shift = %(s)s")
    rows = frappe.db.sql(
        f"""SELECT dp.name AS proof, dp.driver, dp.cash_collected AS cash, dp.payment_entry,
               IFNULL(dp.shift, '') AS shift, DATE(dp.creation) AS day,
               sh.status AS shift_status, sh.start_time, sh.end_time,
               dn.customer, dn.customer_name, pe.docstatus AS pe_docstatus
            FROM `tabDelivery Proof` dp
            LEFT JOIN `tabDriver Shift` sh ON sh.name = dp.shift
            LEFT JOIN `tabDelivery Note` dn ON dn.name = dp.delivery_note
            LEFT JOIN `tabPayment Entry` pe ON pe.name = dp.payment_entry
            WHERE {' AND '.join(conds)} ORDER BY dp.creation""",
        params, as_dict=True)
    agg = {}
    for r in rows:
        k = tuple(str(r[x]) for x in keys)
        a = agg.setdefault(k, {"deliveries": 0, "cash": 0, "payment_entries": [], "statuses": set(),
                               "missing_entry": 0, "_shifts": set(), "_drivers": set(), "_customers": {}, "_days": set()})
        a["deliveries"] += 1
        a["cash"] += r["cash"] or 0
        a["_shifts"].add(r["shift"] or "No shift")
        a["_drivers"].add(r["driver"])
        a["_customers"][r["customer"]] = r["customer_name"]
        a["_days"].add(str(r["day"]))
        if "shift" in keys:
            a["shift_status"] = r["shift_status"] or ""
            a["start_time"], a["end_time"] = r["start_time"], r["end_time"]
        if r["payment_entry"]:
            a["payment_entries"].append(r["payment_entry"])
            a["statuses"].add(STATUS.get(r["pe_docstatus"], "Missing"))
        else:
            a["missing_entry"] += 1
    out = []
    for a in agg.values():
        st = sorted(a["statuses"])
        if a["missing_entry"]:
            st.append(f"{a['missing_entry']} without Payment Entry")
        drivers = sorted(a["_drivers"])
        custs = a["_customers"]
        row = {
            "shift": ", ".join(sorted(a["_shifts"])) if "shift" in keys else "",
            "shift_status": a.get("shift_status", ""), "start_time": a.get("start_time"), "end_time": a.get("end_time"),
            "day": ", ".join(sorted(a["_days"])) if "day" in keys else "",
            "driver": ", ".join(drivers) if "driver" in keys else "",
            "driver_name": ", ".join(filter(None, (frappe.db.get_value("Driver", d, "full_name") for d in drivers))) if "driver" in keys else "",
            "customer": ", ".join(str(c) for c in custs) if "customer" in keys else "",
            "customer_name": ", ".join(str(n) for n in custs.values()) if "customer" in keys else "",
            "deliveries": a["deliveries"], "cash": a["cash"],
            "payment_entries": ", ".join(a["payment_entries"]), "entry_status": ", ".join(st),
        }
        out.append(row)
    return out


def execute(filters=None):
    f = frappe._dict(filters or {})
    if not f.from_date or not f.to_date:
        frappe.throw(_("From Date and To Date are required"))
    gb = f.get("group_by") or "Shift & Customer"
    rows = get_data(f.from_date, f.to_date, f.get("driver"), f.get("customer"), f.get("shift"), gb)
    keys = GROUPS[gb]
    cols = []
    if "shift" in keys:
        cols += [{"label": _("Shift"), "fieldname": "shift", "fieldtype": "Data", "width": 110},
                 {"label": _("Shift Status"), "fieldname": "shift_status", "fieldtype": "Data", "width": 90},
                 {"label": _("Start"), "fieldname": "start_time", "fieldtype": "Datetime", "width": 140},
                 {"label": _("End"), "fieldname": "end_time", "fieldtype": "Datetime", "width": 140}]
    if "day" in keys:
        cols.append({"label": _("Day"), "fieldname": "day", "fieldtype": "Data", "width": 100})
    if "driver" in keys:
        cols += [{"label": _("Driver"), "fieldname": "driver", "fieldtype": "Data", "width": 110},
                 {"label": _("Driver Name"), "fieldname": "driver_name", "fieldtype": "Data", "width": 140}]
    if "customer" in keys:
        cols += [{"label": _("Customer"), "fieldname": "customer", "fieldtype": "Data", "width": 130},
                 {"label": _("Customer Name"), "fieldname": "customer_name", "fieldtype": "Data", "width": 160}]
    cols += [{"label": _("Deliveries"), "fieldname": "deliveries", "fieldtype": "Int", "width": 90},
             {"label": _("Cash Collected"), "fieldname": "cash", "fieldtype": "Currency", "width": 130},
             {"label": _("Payment Entries"), "fieldname": "payment_entries", "fieldtype": "Data", "width": 220},
             {"label": _("Entry Status"), "fieldname": "entry_status", "fieldtype": "Data", "width": 160}]
    return cols, rows
