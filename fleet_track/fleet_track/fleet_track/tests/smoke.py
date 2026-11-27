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


def _mk(doctype, name_field, name, **kw):
    if not frappe.db.exists(doctype, name):
        frappe.get_doc({"doctype": doctype, name_field: name, **kw}).insert(ignore_permissions=True)
    return name


def _make_delivery_note():
    company = frappe.db.get_value("Company", {}, "name")
    _mk("UOM", "uom_name", "Nos")
    _mk("Item Group", "item_group_name", "All Item Groups", is_group=1)
    _mk("Customer Group", "customer_group_name", "All Customer Groups", is_group=1)
    _mk("Territory", "territory_name", "All Territories", is_group=1)
    _mk("Item Group", "item_group_name", "Masar Items", parent_item_group="All Item Groups")
    _mk("Customer Group", "customer_group_name", "Masar Customers", parent_customer_group="All Customer Groups")
    _mk("Territory", "territory_name", "Masar Area", parent_territory="All Territories")
    cust = _mk("Customer", "customer_name", "Masar Test Customer",
               customer_group="Masar Customers", territory="Masar Area")
    item = _mk("Item", "item_code", "MASAR-TEST-ITEM", item_name="Masar test item",
               item_group="Masar Items", stock_uom="Nos", is_stock_item=0)
    year = str(frappe.utils.getdate().year)
    if not frappe.db.exists("Fiscal Year", year):
        frappe.get_doc({"doctype": "Fiscal Year", "year": year, "year_start_date": year + "-01-01",
                        "year_end_date": year + "-12-31"}).insert(ignore_permissions=True)
    cur = frappe.db.get_value("Company", company, "default_currency")
    if not frappe.db.exists("Price List", "Masar Test Price List"):
        frappe.get_doc({"doctype": "Price List", "price_list_name": "Masar Test Price List",
                        "currency": cur, "selling": 1, "enabled": 1}).insert(ignore_permissions=True)
    dn = frappe.get_doc({"doctype": "Delivery Note", "customer": cust, "company": company,
                         "currency": cur, "conversion_rate": 1, "selling_price_list": "Masar Test Price List",
                         "price_list_currency": cur, "plc_conversion_rate": 1,
                         "items": [{"item_code": item, "qty": 1, "rate": 100}]}).insert(ignore_permissions=True)
    return dn.name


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
    dn = _make_delivery_note()
    frappe.set_user(email)
    r = api.report_stop(dn, "Arrived", latitude=30.05, longitude=31.25)
    _ok(bool(r.get("proof")), "report_stop Arrived creates a proof")
    r = api.report_stop(dn, "Delivered", latitude=30.05, longitude=31.25, cash_collected=100)
    proof = r["proof"]
    _ok(frappe.db.get_value("Delivery Proof", proof, "status") == "Delivered", "report_stop Delivered saved")
    png = ("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGD4DwABBAEAfbLI3wAAAABJRU5ErkJggg==")
    a = api.attach_proof(proof, "photo", "p.png", png)
    _ok(bool(a.get("file_url")), "attach_proof stores a photo")
    _ok(frappe.db.get_value("Delivery Proof", proof, "photo") == a["file_url"], "proof links the photo")
    api.attach_proof(proof, "signature", "s.png", png)
    try:
        api.attach_proof(proof, "other", "x.png", png)
        _ok(False, "attach_proof rejects invalid kind")
    except frappe.ValidationError:
        _ok(True, "attach_proof rejects invalid kind")
    r = api.report_stop(dn, "Failed", failure_reason="Customer absent")
    _ok(frappe.db.get_value("Delivery Proof", r["proof"], "failure_reason") == "Customer absent", "report_stop Failed saved reason")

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
    from fleet_track.fleet_track.report.sales_vs_collected.sales_vs_collected import execute as svc
    from fleet_track.fleet_track.report.lease_liability_schedule.lease_liability_schedule import execute as lease
    company = frappe.db.get_value("Company", {}, "name")
    for gb in ("Customer", "Invoice"):
        cols, rows = svc({"company": company, "from_date": "2020-01-01", "to_date": "2030-12-31", "group_by": gb, "driver": drv})
        _ok(len(cols) >= 5 and isinstance(rows, list), "Sales vs Collected runs (" + gb + ")")
    cols, rows, msg = lease({"payment": 1000, "periods": 36, "payments_per_year": "12", "annual_rate": 12,
                             "start_date": "2026-01-01", "initial_direct_costs": 500, "incentives": 200})
    _ok(len(rows) == 36 and abs(rows[-1]["closing"]) < 0.01 and abs(rows[-1]["rou_nbv"]) < 0.01,
        "lease schedule ends at zero liability and zero ROU")
    _ok(abs(rows[0]["opening"] - 30107.51) < 0.01, "lease initial liability matches annuity formula")
    api.archive_old_logs()
    _ok(True, "archive_old_logs runs")
    print("ALL API CHECKS PASSED")
