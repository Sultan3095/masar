"""What items cost, split by cost center, project and one accounting dimension.

Purchase Cost source: submitted Purchase Invoice items (returns count as negative cost), by the invoice posting date,
in company currency, using the net amount (before tax). Cost center and project are the ones on the invoice row.
Accounting Dimension filter: pick one of your Accounting Dimensions; its value on each row is shown, and you can
filter to one value. Group By: Item, Cost Center, Project, Accounting Dimension, or Item & Cost Center.
Cost Basis filter: COGS (default) = quantity sold x valuation rate at the time of sale, from Delivery Notes and stock-updating
Sales Invoices; Purchase Cost = purchase invoice net amounts. Neither is an allocation of overhead.
"""
import re

import frappe
from frappe import _

GROUPS = {"Item": ("item_code",), "Cost Center": ("cost_center",), "Project": ("project",),
          "Accounting Dimension": ("dimension",), "Item & Cost Center": ("item_code", "cost_center")}


def _dimension_column(dimension, tables=("Purchase Invoice Item",)):
    if not dimension:
        return None
    fieldname = frappe.db.get_value("Accounting Dimension", dimension, "fieldname")
    if not fieldname or not re.fullmatch(r"[a-z0-9_]+", fieldname) or not all(frappe.db.has_column(t, fieldname) for t in tables):
        frappe.throw(_("Accounting Dimension {0} is not set up on the documents this report reads").format(dimension))
    return fieldname


BASES = ("COGS", "Purchase Cost")


def _cogs_sql(dcol, extra):
    """Cost of goods sold = quantity sold x the valuation rate ERPNext recorded when the stock left (incoming_rate).
    Sources: Delivery Note items, and Sales Invoice items only when that invoice moved the stock itself (Update Stock),
    so nothing is counted twice. Returns come through with negative quantity."""
    dsel = f"IFNULL(t.`{dcol}`, '')" if dcol else "''"
    parts = []
    for child, parent, where in (("Delivery Note Item", "Delivery Note", "d.docstatus = 1"),
                                 ("Sales Invoice Item", "Sales Invoice", "d.docstatus = 1 AND d.update_stock = 1")):
        parts.append(
            f"""SELECT t.item_code, t.item_name, IFNULL(t.cost_center, '') AS cost_center, IFNULL(t.project, '') AS project,
                  {dsel} AS dimension, t.qty AS qty, t.qty * t.incoming_rate AS cost,
                  d.name AS doc
                FROM `tab{child}` t JOIN `tab{parent}` d ON d.name = t.parent
                WHERE {where} AND d.company = %(company)s AND d.posting_date BETWEEN %(from_date)s AND %(to_date)s
                  AND IFNULL(t.is_free_item, 0) = 0 {extra}""")
    return " UNION ALL ".join(parts)


def get_data(f):
    basis = f.get("cost_basis") or "COGS"
    if basis not in BASES:
        frappe.throw(_("Unknown Cost Basis"))
    tables = ("Purchase Invoice Item",) if basis == "Purchase Cost" else ("Delivery Note Item", "Sales Invoice Item")
    dcol = _dimension_column(f.get("dimension"), tables)
    dsel = f"IFNULL(pii.`{dcol}`, '')" if dcol else "''"
    extra = ""
    if f.get("cost_center"):
        extra += " AND t.cost_center = %(cost_center)s"
    if f.get("project"):
        extra += " AND t.project = %(project)s"
    if dcol and f.get("dimension_value"):
        extra += f" AND t.`{dcol}` = %(dimension_value)s"
    if basis == "COGS":
        rows = frappe.db.sql(
            f"""SELECT x.item_code, MAX(x.item_name) AS item_name, x.cost_center, x.project, x.dimension,
                  SUM(x.qty) AS qty, SUM(x.cost) AS cost, COUNT(DISTINCT x.doc) AS invoices
                FROM ({_cogs_sql(dcol, extra)}) x GROUP BY x.item_code, x.cost_center, x.project, x.dimension""",
            f, as_dict=True)
    else:
        conds = ["pi.docstatus = 1", "pi.company = %(company)s", "pi.posting_date BETWEEN %(from_date)s AND %(to_date)s"]
        if f.get("cost_center"):
            conds.append("pii.cost_center = %(cost_center)s")
        if f.get("project"):
            conds.append("pii.project = %(project)s")
        if dcol and f.get("dimension_value"):
            conds.append(f"pii.`{dcol}` = %(dimension_value)s")
        rows = frappe.db.sql(
            f"""SELECT pii.item_code, MAX(pii.item_name) AS item_name, IFNULL(pii.cost_center, '') AS cost_center,
                  IFNULL(pii.project, '') AS project, {dsel} AS dimension,
                  SUM(pii.qty) AS qty, SUM(pii.base_net_amount) AS cost, COUNT(DISTINCT pi.name) AS invoices
                FROM `tabPurchase Invoice Item` pii JOIN `tabPurchase Invoice` pi ON pi.name = pii.parent
                WHERE {' AND '.join(conds)}
                GROUP BY pii.item_code, pii.cost_center, pii.project, {dsel}""",
            f, as_dict=True)
    keys = GROUPS.get(f.get("group_by") or "Item")
    if not keys:
        frappe.throw(_("Unknown Group By"))
    agg = {}
    for r in rows:
        k = tuple(r[x] for x in keys)
        a = agg.setdefault(k, {x: r[x] for x in keys} | {"item_name": r["item_name"] if "item_code" in keys else "",
                                                          "qty": 0, "cost": 0, "invoices": 0})
        a["qty"] += r["qty"] or 0
        a["cost"] += r["cost"] or 0
        a["invoices"] += r["invoices"]
    return sorted(agg.values(), key=lambda a: -a["cost"]), keys, dcol


def execute(filters=None):
    f = frappe._dict(filters or {})
    for k in ("company", "from_date", "to_date"):
        if not f.get(k):
            frappe.throw(_("{0} is required").format(k))
    if (f.get("group_by") == "Accounting Dimension") and not f.get("dimension"):
        frappe.throw(_("Pick an Accounting Dimension to group by it"))
    rows, keys, dcol = get_data(f)
    cur = frappe.db.get_value("Company", f.company, "default_currency")
    cols = []
    if "item_code" in keys:
        cols += [{"label": _("Item"), "fieldname": "item_code", "fieldtype": "Link", "options": "Item", "width": 150},
                 {"label": _("Item Name"), "fieldname": "item_name", "fieldtype": "Data", "width": 190}]
    if "cost_center" in keys:
        cols.append({"label": _("Cost Center"), "fieldname": "cost_center", "fieldtype": "Link", "options": "Cost Center", "width": 200})
    if "project" in keys:
        cols.append({"label": _("Project"), "fieldname": "project", "fieldtype": "Link", "options": "Project", "width": 160})
    if "dimension" in keys:
        cols.append({"label": f.get("dimension") or _("Dimension"), "fieldname": "dimension", "fieldtype": "Data", "width": 180})
    cols += [{"label": _("Qty"), "fieldname": "qty", "fieldtype": "Float", "width": 90},
             {"label": _("Invoices"), "fieldname": "invoices", "fieldtype": "Int", "width": 80},
             {"label": _("Cost (net)") if (f.get("cost_basis") or "COGS") != "COGS" else _("COGS"), "fieldname": "cost", "fieldtype": "Currency", "options": cur, "width": 140}]
    total = sum(r["cost"] for r in rows)
    chart = {"data": {"labels": [str(r.get(keys[0]) or _("(none)")) for r in rows[:12]],
                      "datasets": [{"name": _("Cost"), "values": [r["cost"] for r in rows[:12]]}]}, "type": "bar"}
    summary = [{"label": _("Total cost (net)"), "value": total, "datatype": "Currency", "currency": cur}]
    return cols, rows, (_("Company currency ({0}). COGS: quantity x valuation rate at sale; returns are negative.") if (f.get("cost_basis") or "COGS") == "COGS" else _("Company currency ({0}). Purchase invoice net amounts; returns are negative.")).format(cur), chart, summary
