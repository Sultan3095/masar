"""Per month: invoiced, credit notes, net sales, cash actually collected, and collected as a share of net sales.

Invoiced = submitted Sales Invoices (not returns), by posting date, in company currency.
Credit notes = submitted Sales Invoice returns, by posting date.
Collected = submitted Payment Entries of type Receive from customers, by posting date, in company currency.
It includes advances that are not yet applied to an invoice, so a month can show more than 100%.
This is a cash and billing view of the ledger. Revenue recognition (ASC 606) and any allowance for
doubtful accounts are accounting judgments for the accountant and are not calculated here.
"""
import frappe
from frappe import _


def execute(filters=None):
    f = frappe._dict(filters or {})
    for k in ("company", "from_date", "to_date"):
        if not f.get(k):
            frappe.throw(_("{0} is required").format(k))
    inv = frappe.db.sql(
        """SELECT DATE_FORMAT(posting_date, '%%Y-%%m') m,
             SUM(CASE WHEN is_return = 0 THEN base_grand_total ELSE 0 END) sold,
             SUM(CASE WHEN is_return = 1 THEN -base_grand_total ELSE 0 END) cn
           FROM `tabSales Invoice` WHERE docstatus = 1 AND company = %s AND posting_date BETWEEN %s AND %s GROUP BY m""",
        (f.company, f.from_date, f.to_date), as_dict=True)
    pay = frappe.db.sql(
        """SELECT DATE_FORMAT(posting_date, '%%Y-%%m') m, SUM(base_paid_amount) collected FROM `tabPayment Entry`
           WHERE docstatus = 1 AND payment_type = 'Receive' AND party_type = 'Customer' AND company = %s
             AND posting_date BETWEEN %s AND %s GROUP BY m""",
        (f.company, f.from_date, f.to_date), as_dict=True)
    by = {}
    for r in inv:
        by.setdefault(r.m, {"sold": 0, "cn": 0, "collected": 0}).update(sold=r.sold or 0, cn=r.cn or 0)
    for r in pay:
        by.setdefault(r.m, {"sold": 0, "cn": 0, "collected": 0})["collected"] = r.collected or 0
    rows = []
    for m in sorted(by):
        v = by[m]
        net = v["sold"] - v["cn"]
        rows.append({"month": m, "sold": v["sold"], "credit_notes": v["cn"], "net_sales": net, "collected": v["collected"],
                     "collected_pct": (v["collected"] / net * 100) if net else 0, "gap": net - v["collected"]})
    cur = frappe.db.get_value("Company", f.company, "default_currency")
    cols = [
        {"label": _("Month"), "fieldname": "month", "fieldtype": "Data", "width": 90},
        {"label": _("Invoiced"), "fieldname": "sold", "fieldtype": "Currency", "options": cur, "width": 130},
        {"label": _("Credit Notes"), "fieldname": "credit_notes", "fieldtype": "Currency", "options": cur, "width": 120},
        {"label": _("Net Sales"), "fieldname": "net_sales", "fieldtype": "Currency", "options": cur, "width": 130},
        {"label": _("Collected"), "fieldname": "collected", "fieldtype": "Currency", "options": cur, "width": 130},
        {"label": _("Collected %"), "fieldname": "collected_pct", "fieldtype": "Percent", "width": 100},
        {"label": _("Net Sales minus Collected"), "fieldname": "gap", "fieldtype": "Currency", "options": cur, "width": 160},
    ]
    chart = {"data": {"labels": [r["month"] for r in rows],
                      "datasets": [{"name": _("Net Sales"), "values": [r["net_sales"] for r in rows]},
                                   {"name": _("Collected"), "values": [r["collected"] for r in rows]}]},
             "type": "bar"}
    tn = sum(r["net_sales"] for r in rows); tc = sum(r["collected"] for r in rows)
    summary = [{"label": _("Net sales"), "value": tn, "datatype": "Currency", "currency": cur},
               {"label": _("Collected"), "value": tc, "datatype": "Currency", "currency": cur},
               {"label": _("Collected %"), "value": (tc / tn * 100) if tn else 0, "datatype": "Percent"}]
    return cols, rows, _("Company currency ({0}). Collected includes advances not yet applied to an invoice.").format(cur), chart, summary
