"""Sales vs Collected, per customer or per invoice.

Linkage used (ERPNext's own accounting links, nothing custom):
  Sold          = Sales Invoice grand total (submitted, not a return)
  Collected     = Payment Entry Reference rows pointing at the invoice (submitted Receive entries)
  Deductions    = submitted Sales Invoice returns (credit notes) with return_against = the invoice
  Other         = whatever else settled the invoice (journal entries, advances allocated through
                  the payment ledger), computed so the columns always add up to Sold
  Outstanding   = the invoice's own outstanding_amount (ERPNext's source of truth)
Unallocated advances (Payment Entries with money not yet applied to an invoice) are shown per customer.
Amounts are in company currency; multi-currency invoices are converted at the invoice rate.
"""
import frappe
from frappe import _


def _status(sold, outstanding):
    if outstanding <= 0.005:
        return "Paid"
    if abs(outstanding - sold) <= 0.005:
        return "Unpaid"
    return "Partly Paid"


def execute(filters=None):
    f = frappe._dict(filters or {})
    if not f.company or not f.from_date or not f.to_date:
        frappe.throw(_("Company, From Date and To Date are required"))
    by_invoice = f.get("group_by") == "Invoice"

    conds = ["si.docstatus = 1", "si.is_return = 0", "si.company = %(company)s",
             "si.posting_date BETWEEN %(from_date)s AND %(to_date)s"]
    if f.get("customer"):
        conds.append("si.customer = %(customer)s")
    if f.get("driver"):
        conds.append("""EXISTS (SELECT 1 FROM `tabSales Invoice Item` sii
            JOIN `tabDelivery Proof` dp ON dp.delivery_note = sii.delivery_note
            WHERE sii.parent = si.name AND dp.driver = %(driver)s)""")

    rows = frappe.db.sql(
        f"""SELECT si.name AS invoice, si.customer, si.customer_name, si.posting_date, si.due_date,
              IFNULL(si.conversion_rate, 1) AS rate,
              si.base_grand_total AS sold,
              (si.outstanding_amount + IFNULL((SELECT SUM(r2.outstanding_amount) FROM `tabSales Invoice` r2
                 WHERE r2.return_against = si.name AND r2.docstatus = 1 AND r2.is_return = 1
                   AND r2.update_outstanding_for_self = 1), 0)) * IFNULL(si.conversion_rate, 1) AS outstanding,
              IFNULL((SELECT SUM(per.allocated_amount) FROM `tabPayment Entry Reference` per
                 JOIN `tabPayment Entry` pe ON pe.name = per.parent
                 WHERE per.reference_doctype = 'Sales Invoice' AND per.reference_name = si.name
                   AND pe.docstatus = 1 AND pe.payment_type = 'Receive'), 0) * IFNULL(si.conversion_rate, 1) AS collected,
              IFNULL((SELECT -SUM(r.base_grand_total) FROM `tabSales Invoice` r
                 WHERE r.return_against = si.name AND r.docstatus = 1 AND r.is_return = 1), 0) AS deductions
            FROM `tabSales Invoice` si WHERE {' AND '.join(conds)}
            ORDER BY si.customer, si.posting_date, si.name""",
        f, as_dict=True,
    )
    for r in rows:
        dns = frappe.db.sql_list(
            "SELECT DISTINCT delivery_note FROM `tabSales Invoice Item` WHERE parent = %s AND IFNULL(delivery_note, '') != ''", r["invoice"])
        prf = frappe.get_all("Delivery Proof", filters={"delivery_note": ["in", dns]} if dns else {"name": ""},
                             fields=["driver", "status", "cash_collected"])
        r["delivery_notes"] = ", ".join(dns)
        r["drivers"] = ", ".join(sorted({p["driver"] for p in prf}))
        r["delivery_status"] = ", ".join(sorted({p["status"] for p in prf})) or ("No proof yet" if dns else "No delivery note")
        r["driver_cash"] = sum((p["cash_collected"] or 0) for p in prf if p["status"] == "Delivered")
        r["other"] = r["sold"] - r["deductions"] - r["collected"] - r["outstanding"]
        r["status"] = _status(r["sold"], r["outstanding"])

    adv_filters = {"company": f.company, "customer": f.get("customer")}
    adv = frappe.db.sql(
        """SELECT party AS customer, SUM(unallocated_amount) AS advances FROM `tabPayment Entry`
           WHERE docstatus = 1 AND party_type = 'Customer' AND payment_type = 'Receive'
             AND company = %(company)s AND unallocated_amount > 0
             AND (%(customer)s IS NULL OR party = %(customer)s)
           GROUP BY party""", adv_filters, as_dict=True)
    adv_by_cust = {a["customer"]: a["advances"] for a in adv}

    if not by_invoice:
        agg = {}
        for r in rows:
            a = agg.setdefault(r["customer"], {"customer": r["customer"], "customer_name": r["customer_name"],
                                               "sold": 0, "collected": 0, "deductions": 0, "other": 0, "outstanding": 0})
            for k in ("sold", "collected", "deductions", "other", "outstanding"):
                a[k] += r[k] or 0
        for c, amt in adv_by_cust.items():
            if c not in agg:
                agg[c] = {"customer": c, "customer_name": frappe.db.get_value("Customer", c, "customer_name"),
                          "sold": 0, "collected": 0, "deductions": 0, "other": 0, "outstanding": 0}
        rows = list(agg.values())
        for a in rows:
            a["advances"] = adv_by_cust.get(a["customer"], 0)
            a["status"] = _status(a["sold"], a["outstanding"]) if a["sold"] else ""

    cur = frappe.db.get_value("Company", f.company, "default_currency")

    def cur_col(label, name, w=120):
        return {"label": _(label), "fieldname": name, "fieldtype": "Currency", "options": cur, "width": w}

    cols = []
    if by_invoice:
        cols += [{"label": _("Invoice"), "fieldname": "invoice", "fieldtype": "Link", "options": "Sales Invoice", "width": 150},
                 {"label": _("Date"), "fieldname": "posting_date", "fieldtype": "Date", "width": 95}]
    cols += [{"label": _("Customer"), "fieldname": "customer", "fieldtype": "Link", "options": "Customer", "width": 140},
             {"label": _("Customer Name"), "fieldname": "customer_name", "fieldtype": "Data", "width": 160},
             cur_col("Sold", "sold"), cur_col("Collected (Payment Entries)", "collected", 150),
             cur_col("Deductions (Credit Notes)", "deductions", 150), cur_col("Other Settlements", "other"),
             cur_col("Outstanding", "outstanding")]
    if not by_invoice:
        cols.append(cur_col("Unallocated Advances", "advances", 140))
    cols.append({"label": _("Status"), "fieldname": "status", "fieldtype": "Data", "width": 100})
    if by_invoice:
        cols += [{"label": _("Delivery Notes"), "fieldname": "delivery_notes", "fieldtype": "Data", "width": 160},
                 {"label": _("Driver(s)"), "fieldname": "drivers", "fieldtype": "Data", "width": 130},
                 {"label": _("Delivery Status"), "fieldname": "delivery_status", "fieldtype": "Data", "width": 120},
                 cur_col("Cash Reported by Driver", "driver_cash", 150)]
    msg = None
    if by_invoice and adv_by_cust:
        msg = _("Unallocated advances not applied to any invoice: {0}").format(
            ", ".join(f"{c}: {a:,.2f}" for c, a in adv_by_cust.items()))
    tot = {k: sum((r.get(k) or 0) for r in rows) for k in ("sold", "collected", "deductions", "outstanding")}
    summary = [
        {"label": _("Sold"), "value": tot["sold"], "datatype": "Currency", "currency": cur, "indicator": "Blue"},
        {"label": _("Collected"), "value": tot["collected"], "datatype": "Currency", "currency": cur, "indicator": "Green"},
        {"label": _("Outstanding"), "value": tot["outstanding"], "datatype": "Currency", "currency": cur, "indicator": "Orange"},
        {"label": _("Collected %"), "value": (tot["collected"] / tot["sold"] * 100) if tot["sold"] else 0,
         "datatype": "Percent", "indicator": "Green"},
    ]
    top = sorted(rows, key=lambda r: -(r.get("sold") or 0))[:10]
    chart = None
    if top:
        key = "invoice" if by_invoice else "customer_name"
        chart = {"data": {"labels": [str(r.get(key) or r.get("customer")) for r in top],
                          "datasets": [{"name": _("Sold"), "values": [r["sold"] for r in top]},
                                       {"name": _("Collected"), "values": [r["collected"] for r in top]}]},
                 "type": "bar", "colors": ["#2E8BC0", "#3DAA6E"]}
    return cols, rows, msg, chart, summary
