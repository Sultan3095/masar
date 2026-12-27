app_name = "fleet_track"
app_title = "Masar"
app_publisher = "Masar"
app_description = "Masar: driver and field tracking for ERPNext"
app_license = "MIT"
required_apps = ["erpnext"]

scheduler_events = {
    "daily": ["fleet_track.fleet_track.api.archive_old_logs"],
}

after_install = "fleet_track.install.after_install"

doctype_js = {"Sales Invoice": "public/js/sales_invoice.js"}
