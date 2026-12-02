import json, sys, urllib.parse
from playwright.sync_api import sync_playwright

seed = json.load(open("/tmp/seed.json"))
co = urllib.parse.quote(seed["company"])
base = "http://127.0.0.1:8000"
shots = [
    ("01_sales_vs_collected_by_customer", f"/app/query-report/Sales%20vs%20Collected?company={co}&from_date=2020-01-01&to_date=2030-12-31&group_by=Customer", ".report-summary"),
    ("02_sales_vs_collected_by_invoice", f"/app/query-report/Sales%20vs%20Collected?company={co}&from_date=2020-01-01&to_date=2030-12-31&group_by=Invoice", ".report-summary"),
    ("03_driver_shift_close_by_driver_customer", "/app/query-report/Driver%20Shift%20Close?from_date=2020-01-01&to_date=2030-12-31&group_by=Driver%20%26%20Customer", ".dt-scrollable"),
    ("04_driver_shift_close_by_shift", "/app/query-report/Driver%20Shift%20Close?from_date=2020-01-01&to_date=2030-12-31&group_by=Shift", ".dt-scrollable"),
    ("05_lease_liability_schedule", "/app/query-report/Lease%20Liability%20Schedule?payment=1000&periods=36&annual_rate=12&payments_per_year=12&start_date=2026-01-01", ".dt-scrollable"),
    ("10_customer_statement", f"/app/query-report/Customer%20Statement?company={co}&party=Masar%20Test%20Customer&from_date=2020-01-01&to_date=2030-12-31", ".report-summary"),
    ("11_customers_and_suppliers", f"/app/query-report/Customers%20and%20Suppliers?company={co}&party_type=Customer&to_date=2030-12-31", ".report-summary"),
    ("12_monthly_revenue_and_collection", f"/app/query-report/Monthly%20Revenue%20and%20Collection?company={co}&from_date=2020-01-01&to_date=2030-12-31", ".report-summary"),
    ("13_daily_driver_collection", "/app/query-report/Driver%20Shift%20Close?from_date=2020-01-01&to_date=2030-12-31&group_by=Day%20%26%20Driver", ".dt-scrollable"),
    ("14_overdue_debts", f"/app/query-report/Overdue%20Debts?company={co}&as_of=2030-12-31", ".report-summary"),
    ("15_item_cost_breakdown", f"/app/query-report/Item%20Cost%20Breakdown?company={co}&from_date=2020-01-01&to_date=2030-12-31", ".report-summary"),
    ("16_supplier_statement", f"/app/query-report/Supplier%20Statement?company={co}&party=Masar%20Test%20Supplier&from_date=2020-01-01&to_date=2030-12-31", ".report-summary"),
    ("17_driver_efficiency", "/app/query-report/Driver%20Efficiency?from_date=2020-01-01&to_date=2030-12-31", ".dt-scrollable"),
    ("18_masar_settings", "/app/masar-settings", ".layout-main"),
    ("06_driver_shift_list", "/app/driver-shift", ".list-row"),
    ("07_delivery_proof_list", "/app/delivery-proof", ".list-row"),
]
if seed.get("draft_payment_entry"):
    shots.append(("08_draft_payment_entry", "/app/payment-entry/" + urllib.parse.quote(seed["draft_payment_entry"]), ".form-layout"))
if seed.get("invoice"):
    shots.append(("09_invoice_with_masar_trace", "/app/sales-invoice/" + urllib.parse.quote(seed["invoice"]), "text=Masar trace"))

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={"width": 1440, "height": 950})
    pg.on("console", lambda m: print("CONSOLE", m.type, m.text[:160]) if m.type == "error" else None)
    pg.on("pageerror", lambda e: print("PAGEERROR", str(e)[:200]))
    pg.goto(base + "/login")
    pg.wait_for_selector("#login_email", timeout=90000)
    pg.fill("#login_email", "Administrator")
    pg.fill("#login_password", "admin")
    try:
        pg.click(".btn-login", timeout=8000)
    except Exception:
        pg.keyboard.press("Enter")
    try:
        pg.wait_for_url("**/app**", timeout=90000)
    except Exception:
        pg.wait_for_selector(".page-head, .layout-main, .navbar", timeout=90000)
    pg.wait_for_timeout(3000)

    def snap(prefix):
        for name, url, wait in shots:
            take(prefix, name, url, wait)

    def take(prefix, name, url, wait):
        try:
            pg.goto(base + url)
            pg.wait_for_timeout(2000)
            # the dashboard sections (the Masar trace on an invoice) start collapsed
            pg.evaluate("""() => {
                document.querySelectorAll('.form-dashboard, .form-dashboard-section, .collapse').forEach(
                    (e) => e.classList.remove('hidden', 'collapsed', 'collapse'));
            }""")
            pg.wait_for_selector(wait, timeout=60000)
            pg.wait_for_timeout(4000)
            pg.screenshot(path=f"shots/{prefix}{name}.png")
            print("OK", prefix + name)
        except Exception as e:
            print("FAILED", prefix + name, str(e)[:200])
            try:
                print("DIAG", name, pg.evaluate("""() => ({
                    loaded: !!(frappe.ui.form.handlers && frappe.ui.form.handlers['Sales Invoice'] && Object.keys(frappe.ui.form.handlers['Sales Invoice']).length),
                    refresh: !!(frappe.ui.form.handlers['Sales Invoice'] || {}).refresh,
                    docstatus: cur_frm && cur_frm.doc && cur_frm.doc.docstatus,
                    dashboard_parent: (cur_frm && cur_frm.dashboard && cur_frm.dashboard.parent) ? cur_frm.dashboard.parent.attr('class') + ' | ' + cur_frm.dashboard.parent.text().slice(0, 200) : null,
                    has_toggle: !!(cur_frm && cur_frm.dashboard && cur_frm.dashboard.toggle_visibility),
                    in_dom: document.body.innerText.includes('Masar trace'),
                })"""))
            except Exception as e2:
                print("DIAG failed", str(e2)[:200])
            pg.screenshot(path=f"shots/{prefix}{name}_FAILED.png")

    snap("")
    # Arabic pass: switch the desk language through the desk session itself (the raw REST PUT
    # needs a CSRF token; frappe.call inside the page carries it), capture in Arabic/RTL, switch back
    def set_lang(lang):
        pg.goto(base + "/app")
        pg.wait_for_timeout(3000)
        ok = pg.evaluate("""async (lang) => {
            const r = await frappe.call('frappe.client.set_value', {doctype: 'User', name: 'Administrator', fieldname: 'language', value: lang});
            return !!(r && r.message);
        }""", lang)
        print("language", lang, ":", ok)
        pg.goto(base + "/app")
        pg.wait_for_timeout(5000)

    try:
        set_lang("ar")
        snap("ar_")
    except Exception as e:
        print("ARABIC PASS FAILED", str(e)[:200])
    try:
        set_lang("en")
    except Exception as e2:
        print("language restore failed", str(e2)[:200])
    b.close()
