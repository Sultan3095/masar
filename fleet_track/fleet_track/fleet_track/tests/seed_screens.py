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
        try:
            from erpnext.stock.doctype.delivery_note.delivery_note import make_sales_invoice

            dn = frappe.get_doc("Delivery Note", proof.delivery_note)
            if dn.docstatus == 0:
                dn.submit()
            inv = make_sales_invoice(proof.delivery_note)
            inv.insert(ignore_permissions=True)
            inv.submit()
            out["invoice"] = inv.name
        except Exception:
            out["invoice_error"] = frappe.get_traceback()[-600:]
    frappe.db.commit()
    json.dump(out, open("/tmp/seed.json", "w"))
    print("SEED", out)
