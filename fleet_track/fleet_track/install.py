import frappe


def after_install():
    if not frappe.db.exists("Role", "Fleet Manager"):
        frappe.get_doc({"doctype": "Role", "role_name": "Fleet Manager", "desk_access": 1}).insert(ignore_permissions=True)
    frappe.db.commit()
