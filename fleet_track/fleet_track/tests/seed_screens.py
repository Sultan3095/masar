"""Fills a fresh CI site with the smoke-test data so the desk reports have something to show.
Only used by the screenshot workflow. Writes /tmp/seed.json with the names the screenshots need."""
import json

import frappe


def run():
    from fleet_track.fleet_track.tests import smoke

    smoke.run()
    frappe.set_user("Administrator")
    # a fresh test site never ran the setup wizard; without this the desk redirects to it
    frappe.db.set_single_value("System Settings", "setup_complete", 1)
    for app in ("frappe", "erpnext"):
        if frappe.db.exists("Installed Application", {"app_name": app}):
            frappe.db.set_value("Installed Application", {"app_name": app}, "is_setup_complete", 1)
    out = {"company": frappe.db.get_value("Company", {}, "name")}
    proof = frappe.db.get_value("Delivery Proof", {"status": "Delivered", "payment_entry": ["is", "set"]},
                                ["name", "delivery_note", "payment_entry"], as_dict=True)
    if proof:
        out["draft_payment_entry"] = proof.payment_entry
    # one delivery that goes the whole way: delivery note, invoice, trip, driver cash on delivery
    try:
        from erpnext.stock.doctype.delivery_note.delivery_note import make_sales_invoice
        from fleet_track.fleet_track import api

        email, drv = smoke._make_driver()
        dn = frappe.get_doc("Delivery Note", smoke._make_delivery_note())
        dn.submit()
        inv = make_sales_invoice(dn.name)
        inv.insert(ignore_permissions=True)
        inv.submit()
        smoke._make_trip(drv, dn.name)
        frappe.set_user(email)
        api.report_stop(dn.name, "Delivered", latitude=30.05, longitude=31.25, cash_collected=60, client_ref="seed-1")
        frappe.set_user("Administrator")
        out["invoice"] = inv.name
    except Exception:
        frappe.set_user("Administrator")
        out["invoice_error"] = frappe.get_traceback()[-600:]
    frappe.db.commit()
    json.dump(out, open("/tmp/seed.json", "w"))
    print("SEED", out)
