"""All customers or all suppliers with what was billed, what was settled and the balance, from the General Ledger.
Customer: balance > 0 means they owe you. Supplier: balance > 0 means you owe them. Company currency."""
import frappe
from frappe import _


def execute(filters=None):
    f = frappe._dict(filters or {})
    for k in ("company", "party_type", "to_date"):
        if not f.get(k):
            frappe.throw(_("{0} is required").format(k))
    if f.party_type not in ("Customer", "Supplier"):
        frappe.throw(_("Type must be Customer or Supplier"))
    pt = f.party_type
    sg = 1 if pt == "Customer" else -1
    gl = {r.party: r for r in frappe.db.sql(
        """SELECT party, SUM(debit) d, SUM(credit) c, MAX(posting_date) last_date FROM `tabGL Entry`
           WHERE party_type = %s AND company = %s AND is_cancelled = 0 AND posting_date <= %s GROUP BY party""",
        (pt, f.company, f.to_date), as_dict=True)}
    grp = "customer_group" if pt == "Customer" else "supplier_group"
    nm = "customer_name" if pt == "Customer" else "supplier_name"
    parties = frappe.db.sql(f"SELECT name, {nm} AS pname, {grp} AS grp, disabled FROM `tab{pt}`", as_dict=True)
    rows = []
    for p in parties:
        g = gl.get(p.name)
        d, c = (g.d, g.c) if g else (0, 0)
        bal = sg * (d - c)
        if f.get("hide_zero") and not round(bal, 2):
            continue
        rows.append({"party": p.name, "party_name": p.pname, "group": p.grp, "debit": d, "credit": c, "balance": bal,
                     "last_posting": g.last_date if g else None, "disabled": "Yes" if p.disabled else ""})
    rows.sort(key=lambda r: -abs(r["balance"]))
    cur = frappe.db.get_value("Company", f.company, "default_currency")
    cols = [
        {"label": _(pt), "fieldname": "party", "fieldtype": "Link", "options": pt, "width": 160},
        {"label": _("Name"), "fieldname": "party_name", "fieldtype": "Data", "width": 200},
        {"label": _("Group"), "fieldname": "group", "fieldtype": "Data", "width": 140},
        {"label": _("Debit"), "fieldname": "debit", "fieldtype": "Currency", "options": cur, "width": 130},
        {"label": _("Credit"), "fieldname": "credit", "fieldtype": "Currency", "options": cur, "width": 130},
        {"label": _("Balance"), "fieldname": "balance", "fieldtype": "Currency", "options": cur, "width": 140},
        {"label": _("Last Posting"), "fieldname": "last_posting", "fieldtype": "Date", "width": 110},
        {"label": _("Disabled"), "fieldname": "disabled", "fieldtype": "Data", "width": 80},
    ]
    total = sum(r["balance"] for r in rows)
    summary = [{"label": _("Parties"), "value": len(rows), "datatype": "Int"},
               {"label": _("Total balance"), "value": total, "datatype": "Currency", "currency": cur}]
    return cols, rows, _("Company currency ({0}). From the General Ledger.").format(cur), None, summary
