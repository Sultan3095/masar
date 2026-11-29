"""Driver Efficiency: per driver — visits, deliveries, distance driven, sales and collection,
and the two efficiency numbers: sales per visit and sales per kilometer."""
import frappe
from frappe import _


def _columns():
    return [
        {"label": _("Driver"), "fieldname": "driver_name", "fieldtype": "Data", "width": 160},
        {"label": _("Visits"), "fieldname": "visits", "fieldtype": "Int", "width": 80},
        {"label": _("Delivered"), "fieldname": "delivered", "fieldtype": "Int", "width": 90},
        {"label": _("Failed"), "fieldname": "failed", "fieldtype": "Int", "width": 80},
        {"label": _("Distance (km)"), "fieldname": "distance_km", "fieldtype": "Float", "width": 110, "precision": 1},
        {"label": _("Sold"), "fieldname": "sold", "fieldtype": "Currency", "width": 120},
        {"label": _("Collected"), "fieldname": "collected", "fieldtype": "Currency", "width": 120},
        {"label": _("Sales per visit"), "fieldname": "sales_per_visit", "fieldtype": "Currency", "width": 120},
        {"label": _("Sales per km"), "fieldname": "sales_per_km", "fieldtype": "Currency", "width": 110},
    ]


def get_data(from_date, to_date, driver=None):
    from fleet_track.fleet_track.api import _haversine_m

    start, end = f"{from_date} 00:00:00", f"{to_date} 23:59:59"
    df = " AND p.driver = %(driver)s" if driver else ""
    lf = " AND driver = %(driver)s" if driver else ""
    proofs = frappe.db.sql(
        f"""SELECT p.driver, p.status, p.delivery_note, p.cash_collected
            FROM `tabDelivery Proof` p
            WHERE p.creation BETWEEN %(start)s AND %(end)s AND p.status IN ('Arrived', 'Delivered', 'Failed'){df}""",
        {"start": start, "end": end, "driver": driver}, as_dict=True)
    drivers = sorted({p["driver"] for p in proofs} |
                     set(frappe.db.sql_list(
                         f"""SELECT DISTINCT driver FROM `tabDriver Location Log`
                             WHERE recorded_at BETWEEN %(start)s AND %(end)s{lf}""",
                         {"start": start, "end": end, "driver": driver})))
    out = []
    for drv in drivers:
        mine = [p for p in proofs if p["driver"] == drv]
        delivered = [p for p in mine if p["status"] == "Delivered"]
        pts = frappe.get_all(
            "Driver Location Log",
            filters={"driver": drv, "recorded_at": ["between", [start, end]]},
            fields=["latitude", "longitude"], order_by="recorded_at asc", limit=20000)
        dist = round(sum(_haversine_m(a["latitude"], a["longitude"], b["latitude"], b["longitude"])
                     for a, b in zip(pts, pts[1:])) / 1000.0, 1)
        dns = [p["delivery_note"] for p in delivered if p["delivery_note"]]
        sold = 0.0
        if dns:
            sold = frappe.db.sql(
                """SELECT COALESCE(SUM(si.base_grand_total), 0) FROM `tabSales Invoice` si
                   WHERE si.docstatus = 1 AND si.is_return = 0 AND EXISTS (
                     SELECT 1 FROM `tabSales Invoice Item` i WHERE i.parent = si.name
                       AND i.delivery_note IN %(dns)s)""", {"dns": dns})[0][0]
        collected = sum((p["cash_collected"] or 0) for p in delivered)
        out.append({
            "driver": drv,
            "driver_name": frappe.db.get_value("Driver", drv, "full_name") or drv,
            "visits": len(mine), "delivered": len(delivered),
            "failed": len([p for p in mine if p["status"] == "Failed"]),
            "distance_km": dist, "sold": sold, "collected": collected,
            "sales_per_visit": round(sold / len(delivered), 2) if delivered else 0,
            "sales_per_km": round(sold / dist, 2) if dist > 0 else 0,
        })
    return out


def execute(filters=None):
    filters = filters or {}
    from_date = filters.get("from_date") or frappe.utils.today()
    to_date = filters.get("to_date") or frappe.utils.today()
    rows = get_data(from_date, to_date, filters.get("driver"))
    return _columns(), rows, None, None, [
        {"value": sum(r["delivered"] for r in rows), "label": _("Delivered"), "datatype": "Int"},
        {"value": round(sum(r["distance_km"] for r in rows), 1), "label": _("Distance (km)"), "datatype": "Float"},
        {"value": sum(r["sold"] for r in rows), "label": _("Sold"), "datatype": "Currency"},
        {"value": sum(r["collected"] for r in rows), "label": _("Collected"), "datatype": "Currency"},
    ]
