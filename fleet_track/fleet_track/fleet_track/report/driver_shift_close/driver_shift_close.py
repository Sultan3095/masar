"""Cash each driver collected in a date range, per customer, with the Payment Entries it relates to.

A "shift" is the date range chosen here (the app does not store shift records yet).
Only Delivered proofs with cash are counted. Payment Entries are the drafts created from those
proofs; "Entry Status" shows whether the accountant has submitted them.
"""
import frappe
from frappe import _

STATUS = {0: "Draft", 1: "Submitted", 2: "Cancelled"}


def get_data(from_date, to_date, driver=None):
    conds = ["dp.status = 'Delivered'", "dp.cash_collected > 0", "DATE(dp.creation) BETWEEN %(f)s AND %(t)s"]
    if driver:
        conds.append("dp.driver = %(d)s")
    rows = frappe.db.sql(
        f"""SELECT dp.name AS proof, dp.driver, dp.cash_collected AS cash, dp.payment_entry,
               dn.customer, dn.customer_name, dp.delivery_note, dp.creation,
               pe.docstatus AS pe_docstatus
            FROM `tabDelivery Proof` dp
            LEFT JOIN `tabDelivery Note` dn ON dn.name = dp.delivery_note
            LEFT JOIN `tabPayment Entry` pe ON pe.name = dp.payment_entry
            WHERE {' AND '.join(conds)} ORDER BY dp.driver, dn.customer, dp.creation""",
        {"f": from_date, "t": to_date, "d": driver}, as_dict=True)
    agg = {}
    for r in rows:
        k = (r["driver"], r["customer"])
        a = agg.setdefault(k, {"driver": r["driver"], "driver_name": frappe.db.get_value("Driver", r["driver"], "full_name"),
                               "customer": r["customer"], "customer_name": r["customer_name"], "deliveries": 0,
                               "cash": 0, "payment_entries": [], "statuses": set(), "missing_entry": 0})
        a["deliveries"] += 1
        a["cash"] += r["cash"] or 0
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
        out.append({"driver": a["driver"], "driver_name": a["driver_name"], "customer": a["customer"],
                    "customer_name": a["customer_name"], "deliveries": a["deliveries"], "cash": a["cash"],
                    "payment_entries": ", ".join(a["payment_entries"]), "entry_status": ", ".join(st)})
    return out


def execute(filters=None):
    f = frappe._dict(filters or {})
    if not f.from_date or not f.to_date:
        frappe.throw(_("From Date and To Date are required"))
    rows = get_data(f.from_date, f.to_date, f.get("driver"))
    cols = [
        {"label": _("Driver"), "fieldname": "driver", "fieldtype": "Link", "options": "Driver", "width": 110},
        {"label": _("Driver Name"), "fieldname": "driver_name", "fieldtype": "Data", "width": 140},
        {"label": _("Customer"), "fieldname": "customer", "fieldtype": "Link", "options": "Customer", "width": 130},
        {"label": _("Customer Name"), "fieldname": "customer_name", "fieldtype": "Data", "width": 160},
        {"label": _("Deliveries"), "fieldname": "deliveries", "fieldtype": "Int", "width": 90},
        {"label": _("Cash Collected"), "fieldname": "cash", "fieldtype": "Currency", "width": 130},
        {"label": _("Payment Entries"), "fieldname": "payment_entries", "fieldtype": "Data", "width": 220},
        {"label": _("Entry Status"), "fieldname": "entry_status", "fieldtype": "Data", "width": 160},
    ]
    return cols, rows
