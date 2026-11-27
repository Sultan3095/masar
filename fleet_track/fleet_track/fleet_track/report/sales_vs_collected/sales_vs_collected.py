import frappe
from frappe import _


def execute(filters=None):
    filters = frappe._dict(filters or {})
    if not filters.company or not filters.from_date or not filters.to_date:
        frappe.throw(_("Company, From Date and To Date are required"))
    by_invoice = filters.get("group_by") == "Invoice"

    conds = ["si.docstatus = 1", "si.company = %(company)s",
             "si.posting_date BETWEEN %(from_date)s AND %(to_date)s"]
    if filters.get("customer"):
        conds.append("si.customer = %(customer)s")
    if filters.get("driver"):
        # invoices whose delivery notes have a proof submitted by this driver
        conds.append("""EXISTS (SELECT 1 FROM `tabSales Invoice Item` sii
            JOIN `tabDelivery Proof` dp ON dp.delivery_note = sii.delivery_note
            WHERE sii.parent = si.name AND dp.driver = %(driver)s)""")

    rows = frappe.db.sql(
        f"""SELECT si.name AS invoice, si.customer, si.customer_name, si.posting_date,
               si.base_grand_total AS invoiced, si.outstanding_amount * IFNULL(si.conversion_rate, 1) AS outstanding
            FROM `tabSales Invoice` si WHERE {' AND '.join(conds)}
            ORDER BY si.customer, si.posting_date""",
        filters, as_dict=True,
    )
    # Credit notes are submitted Sales Invoices with negative totals, so they reduce "invoiced".
    for r in rows:
        r["collected"] = (r["invoiced"] or 0) - (r["outstanding"] or 0)
        r["difference"] = r["outstanding"] or 0
        r["collected_pct"] = (r["collected"] / r["invoiced"] * 100) if r["invoiced"] else 0

    if not by_invoice:
        agg = {}
        for r in rows:
            a = agg.setdefault(r["customer"], {"customer": r["customer"], "customer_name": r["customer_name"],
                                               "invoiced": 0, "collected": 0, "difference": 0, "outstanding": 0})
            for k in ("invoiced", "collected", "difference", "outstanding"):
                a[k] += r[k] or 0
        rows = list(agg.values())
        for a in rows:
            a["collected_pct"] = (a["collected"] / a["invoiced"] * 100) if a["invoiced"] else 0

    cur = frappe.db.get_value("Company", filters.company, "default_currency")
    cols = []
    if by_invoice:
        cols += [{"label": _("Invoice"), "fieldname": "invoice", "fieldtype": "Link", "options": "Sales Invoice", "width": 150},
                 {"label": _("Date"), "fieldname": "posting_date", "fieldtype": "Date", "width": 100}]
    cols += [{"label": _("Customer"), "fieldname": "customer", "fieldtype": "Link", "options": "Customer", "width": 150},
             {"label": _("Customer Name"), "fieldname": "customer_name", "fieldtype": "Data", "width": 180},
             {"label": _("Sold (Invoiced)"), "fieldname": "invoiced", "fieldtype": "Currency", "options": cur, "width": 130},
             {"label": _("Collected"), "fieldname": "collected", "fieldtype": "Currency", "options": cur, "width": 130},
             {"label": _("Difference (Not Collected)"), "fieldname": "difference", "fieldtype": "Currency", "options": cur, "width": 160},
             {"label": _("Collected %"), "fieldname": "collected_pct", "fieldtype": "Percent", "width": 100}]
    return cols, rows
