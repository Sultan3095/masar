import json

import frappe
from frappe.utils import getdate

from fleet_track.fleet_track import metrics


@frappe.whitelist()
def get(chart_name=None, chart=None, no_cache=None, filters=None, from_date=None, to_date=None,
        timespan=None, time_interval=None, heatmap_year=None):
    """Chart data for Dashboard Charts whose source is "Masar Metrics". filters.metric picks the chart."""
    frappe.only_for(("Fleet Manager", "Accounts Manager", "Accounts User", "System Manager"))
    if isinstance(filters, str):
        filters = json.loads(filters or "{}")
    filters = filters or {}
    f0, t0 = metrics.default_range()
    f = getdate(from_date) if from_date else f0
    t = getdate(to_date) if to_date else t0
    metric = filters.get("metric")
    if metric == "trend":
        d = metrics.trend(f, t)
        return {"labels": d["labels"], "datasets": [{"name": "Sold", "values": d["sold"]}, {"name": "Collected", "values": d["collected"]}]}
    if metric == "by_driver":
        d = metrics.by_driver(f, t)
        return {"labels": d["labels"], "datasets": [{"name": "Cash collected", "values": d["cash"]}]}
    if metric == "by_customer":
        d = metrics.by_customer(f, t)
        return {"labels": d["labels"], "datasets": [{"name": "Sold", "values": d["sold"]}, {"name": "Outstanding", "values": d["outstanding"]}]}
    if metric == "aging":
        d = metrics.aging()
        return {"labels": d["labels"], "datasets": [{"name": "Outstanding", "values": d["outstanding"]}]}
    frappe.throw("Unknown metric")
