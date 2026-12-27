"""Overdue customer invoices, oldest first, with how late they are and an aging bucket.

Source: submitted Sales Invoices (not returns) that still have an outstanding amount and a due date before "As of".
Days late = As of minus due date (an invoice with no due date uses its posting date). Outstanding is in company
currency and already reduced by payments and by credit notes. Buckets: 1-30, 31-60, 61-90, 91+ days late.
Group By Customer adds the invoices up per customer.
It lists what is late. Deciding that a debt is uncollectible (a bad-debt allowance under US GAAP) is for the accountant.
"""
import frappe
from frappe import _
from frappe.utils import date_diff

BUCKETS = (("b1", "1-30", 1, 30), ("b2", "31-60", 31, 60), ("b3", "61-90", 61, 90), ("b4", "91+", 91, 10**6))


def get_data(company, as_of, customer=None, group_by="Invoice", min_days=1):
    conds = ["si.docstatus = 1", "si.is_return = 0", "si.company = %(company)s", "si.outstanding_amount > 0.005"]
    if customer:
        conds.append("si.customer = %(customer)s")
    rows = frappe.db.sql(
        f"""SELECT si.name AS invoice, si.customer, si.customer_name, si.posting_date,
              COALESCE(si.due_date, si.posting_date) AS due_date, si.currency,
              (si.outstanding_amount + IFNULL((SELECT SUM(r.outstanding_amount) FROM `tabSales Invoice` r
                 WHERE r.return_against = si.name AND r.docstatus = 1 AND r.is_return = 1
                   AND r.update_outstanding_for_self = 1), 0)) * IFNULL(si.conversion_rate, 1) AS outstanding
            FROM `tabSales Invoice` si WHERE {' AND '.join(conds)}""",
        {"company": company, "customer": customer}, as_dict=True)
    out = []
    for r in rows:
        late = date_diff(as_of, r.due_date)
        if late < max(int(min_days or 1), 1) or r.outstanding <= 0.005:
            continue
        r["days_late"] = late
        for key, _label, lo, hi in BUCKETS:
            r[key] = r.outstanding if lo <= late <= hi else 0
        out.append(r)
    out.sort(key=lambda r: (-r["days_late"], r["invoice"]))
    if group_by == "Customer":
        agg = {}
        for r in out:
            a = agg.setdefault(r.customer, {"customer": r.customer, "customer_name": r.customer_name, "invoices": 0,
                                            "outstanding": 0, "days_late": 0, "due_date": r.due_date,
                                            "b1": 0, "b2": 0, "b3": 0, "b4": 0})
            a["invoices"] += 1
            a["outstanding"] += r.outstanding
            a["days_late"] = max(a["days_late"], r["days_late"])
            a["due_date"] = min(a["due_date"], r.due_date)
            for key, *_x in BUCKETS:
                a[key] += r[key]
        out = sorted(agg.values(), key=lambda a: -a["outstanding"])
    return out


def execute(filters=None):
    f = frappe._dict(filters or {})
    if not f.company or not f.as_of:
        frappe.throw(_("Company and As of date are required"))
    gb = f.get("group_by") or "Invoice"
    rows = get_data(f.company, f.as_of, f.get("customer"), gb, f.get("min_days") or 1)
    cur = frappe.db.get_value("Company", f.company, "default_currency")
    cols = []
    if gb == "Invoice":
        cols += [{"label": _("Invoice"), "fieldname": "invoice", "fieldtype": "Link", "options": "Sales Invoice", "width": 150}]
    cols += [{"label": _("Customer"), "fieldname": "customer", "fieldtype": "Link", "options": "Customer", "width": 130},
             {"label": _("Customer Name"), "fieldname": "customer_name", "fieldtype": "Data", "width": 170}]
    if gb == "Customer":
        cols += [{"label": _("Late Invoices"), "fieldname": "invoices", "fieldtype": "Int", "width": 90}]
    cols += [{"label": (_("Oldest Due Date") if gb == "Customer" else _("Due Date")), "fieldname": "due_date", "fieldtype": "Date", "width": 110},
             {"label": _("Days Late"), "fieldname": "days_late", "fieldtype": "Int", "width": 80},
             {"label": _("Outstanding"), "fieldname": "outstanding", "fieldtype": "Currency", "options": cur, "width": 130}]
    for key, label, *_x in BUCKETS:
        cols.append({"label": label + " " + _("days"), "fieldname": key, "fieldtype": "Currency", "options": cur, "width": 110})
    tot = {k: sum(r.get(k, 0) for r in rows) for k in ("outstanding", "b1", "b2", "b3", "b4")}
    chart = {"data": {"labels": [b[1] for b in BUCKETS], "datasets": [{"name": _("Overdue"), "values": [tot[b[0]] for b in BUCKETS]}]},
             "type": "bar", "colors": ["#e24c4c"]}
    summary = [{"label": _("Overdue total"), "value": tot["outstanding"], "datatype": "Currency", "currency": cur, "indicator": "Red"},
               {"label": (_("Late invoices") if gb == "Invoice" else _("Customers with late invoices")), "value": len(rows), "datatype": "Int"}] + \
              [{"label": b[1] + " " + _("days"), "value": tot[b[0]], "datatype": "Currency", "currency": cur} for b in BUCKETS]
    return cols, rows, _("Company currency ({0}). Outstanding is after payments and credit notes.").format(cur), chart, summary
