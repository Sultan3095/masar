"""API smoke test, run in CI: bench --site t.local execute fleet_track.fleet_track.tests.smoke.run
Raises on the first failed check."""
import json

import frappe
from frappe.utils import add_days, now_datetime

from fleet_track.fleet_track import api


def _ok(cond, msg):
    if not cond:
        raise AssertionError(msg)
    print("OK:", msg)


def _make_driver():
    email = "driver.test@example.com"
    if not frappe.db.exists("User", email):
        frappe.get_doc({"doctype": "User", "email": email, "first_name": "Driver", "send_welcome_email": 0,
                        "roles": [{"role": "System Manager"}]}).insert(ignore_permissions=True)
    emp = frappe.db.get_value("Employee", {"user_id": email})
    if not emp:
        company = frappe.db.get_value("Company", {}, "name")
        if not company:
            if not frappe.db.exists("Warehouse Type", "Transit"):
                frappe.get_doc({"doctype": "Warehouse Type", "name": "Transit"}).insert(ignore_permissions=True)
            frappe.get_doc({"doctype": "Company", "company_name": "Masar Test", "abbr": "MT",
                            "default_currency": "EGP", "country": "Egypt"}).insert(ignore_permissions=True)
            company = "Masar Test"
        if not frappe.db.exists("Gender", "Male"):
            frappe.get_doc({"doctype": "Gender", "gender": "Male"}).insert(ignore_permissions=True)
        emp = frappe.get_doc({"doctype": "Employee", "first_name": "Driver", "gender": "Male",
                              "date_of_birth": "1990-01-01", "date_of_joining": "2020-01-01",
                              "company": company, "user_id": email, "status": "Active"}).insert(ignore_permissions=True).name
    drv = frappe.db.get_value("Driver", {"employee": emp})
    if not drv:
        drv = frappe.get_doc({"doctype": "Driver", "full_name": "Test Driver", "employee": emp,
                              "status": "Active"}).insert(ignore_permissions=True).name
    return email, drv


def run():
    frappe.set_user("Administrator")
    email, drv = _make_driver()
    frappe.set_user(email)

    _ok(api.my_trips() == [], "my_trips returns an empty list for a driver without trips")

    now = now_datetime()
    pts = [
        {"recorded_at": str(add_days(now, 0)), "latitude": 30.05, "longitude": 31.25, "speed_mps": 5, "battery_pct": 80},
        {"recorded_at": str(now.replace(microsecond=0)), "latitude": 30.06, "longitude": 31.26, "speed_mps": 0, "battery_pct": 79},
    ]
    r = api.push_locations(json.dumps(pts))
    _ok(r["received"] == 2 and r["saved"] >= 1, "push_locations saves points")
    r2 = api.push_locations(json.dumps(pts))
    _ok(r2["saved"] == 0, "push_locations is idempotent (duplicates skipped)")

    try:
        api.report_stop("DN-NOPE", "Bogus")
        _ok(False, "report_stop rejects invalid status")
    except frappe.ValidationError:
        _ok(True, "report_stop rejects invalid status")
    try:
        api.report_stop("DN-NOPE", "Failed")
        _ok(False, "report_stop requires a failure reason")
    except frappe.ValidationError:
        _ok(True, "report_stop requires a failure reason")

    frappe.set_user("Administrator")
    live = api.live_positions()
    _ok(any(x["driver"] == drv for x in live), "live_positions includes the driver")
    _ok(all("state" in x for x in live), "live_positions computes a state")
    trk = api.trip_track("NO-TRIP")
    _ok(trk == [], "trip_track returns empty for an unknown trip")
    k = api.kpis()
    _ok(k["drivers_total"] >= 1 and "cash_collected" in k, "kpis returns numbers")
    _ok(isinstance(api.alerts(), list), "alerts returns a list")
    _ok(frappe.db.exists("Page", "masar-live-map") is not None, "live map page is installed")
    api.archive_old_logs()
    _ok(True, "archive_old_logs runs")
    print("ALL API CHECKS PASSED")
