import frappe


def ensure_roles():
    for role, desk in (("Fleet Manager", 1), ("Fleet Driver", 0)):
        if not frappe.db.exists("Role", role):
            frappe.get_doc({"doctype": "Role", "role_name": role, "desk_access": desk}).insert(ignore_permissions=True)


def after_install():
    ensure_roles()
    frappe.db.commit()
