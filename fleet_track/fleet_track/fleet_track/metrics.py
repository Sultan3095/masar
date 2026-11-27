"""Numbers behind the Masar dashboards (ERPNext Number Cards, Dashboard Charts and the app).

All amounts are in company currency. Sold = submitted non-return Sales Invoices. Collected = submitted
Receive Payment Entries (by posting date). Outstanding = invoice outstanding amount.
"""
import frappe
from frappe.utils import add_days, add_months, date_diff, getdate, today

AGING = [("Not due", None, 0), ("1-30", 1, 30), ("31-60", 31, 60), ("61-90", 61, 90), ("90+", 91, None)]


def _company(company=None):
    return company or frappe.defaults.get_user_default("Company") or frappe.db.get_value("Company", {}, "name")


def default_range():
    t = getdate(today())
    return t.replace(day=1), t


def kpis(from_date, to_date, company=None):
    company = _company(company)
    p = {"c": company, "f": from_date, "t": to_date}
    sold, outstanding = frappe.db.sql(
        """SELECT IFNULL(SUM(base_grand_total), 0), IFNULL(SUM(outstanding_amount * IFNULL(conversion_rate, 1)), 0)
           FROM `tabSales Invoice` WHERE docstatus = 1 AND is_return = 0 AND company = %(c)s
             AND posting_date BETWEEN %(f)s AND %(t)s""", p)[0]
    collected = frappe.db.sql(
        """SELECT IFNULL(SUM(base_received_amount), 0) FROM `tabPayment Entry`
           WHERE docstatus = 1 AND payment_type = 'Receive' AND party_type = 'Customer' AND company = %(c)s
             AND posting_date BETWEEN %(f)s AND %(t)s""", p)[0][0]
    overdue = frappe.db.sql(
        """SELECT IFNULL(SUM(outstanding_amount * IFNULL(conversion_rate, 1)), 0) FROM `tabSales Invoice`
           WHERE docstatus = 1 AND is_return = 0 AND company = %(c)s AND outstanding_amount > 0 AND due_date < CURDATE()""",
        p)[0][0]
    pending_cash = frappe.db.sql(
        """SELECT IFNULL(SUM(base_received_amount), 0), COUNT(*) FROM `tabPayment Entry`
           WHERE docstatus = 0 AND payment_type = 'Receive' AND reference_no IN
             (SELECT name FROM `tabDelivery Proof`) AND company = %(c)s""", p)[0]
    return {"sold": float(sold), "collected": float(collected), "outstanding": float(outstanding),
            "collected_pct": (float(collected) / float(sold) * 100) if sold else 0,
            "overdue": float(overdue), "draft_cash": float(pending_cash[0]), "draft_cash_count": int(pending_cash[1])}


def trend(from_date, to_date, company=None):
    """Sold vs collected per day (range up to 62 days) or per month."""
    company = _company(company)
    f, t = getdate(from_date), getdate(to_date)
    monthly = date_diff(t, f) > 62
    fmt = "%%Y-%%m" if monthly else "%%Y-%%m-%%d"
    p = {"c": company, "f": f, "t": t}
    sold = dict(frappe.db.sql(
        f"""SELECT DATE_FORMAT(posting_date, '{fmt}'), SUM(base_grand_total) FROM `tabSales Invoice`
            WHERE docstatus = 1 AND is_return = 0 AND company = %(c)s AND posting_date BETWEEN %(f)s AND %(t)s GROUP BY 1""", p))
    coll = dict(frappe.db.sql(
        f"""SELECT DATE_FORMAT(posting_date, '{fmt}'), SUM(base_received_amount) FROM `tabPayment Entry`
            WHERE docstatus = 1 AND payment_type = 'Receive' AND party_type = 'Customer' AND company = %(c)s
              AND posting_date BETWEEN %(f)s AND %(t)s GROUP BY 1""", p))
    labels, d = [], f
    while d <= t:
        labels.append(d.strftime("%Y-%m" if monthly else "%Y-%m-%d"))
        d = add_months(d.replace(day=1), 1) if monthly else add_days(d, 1)
    labels = list(dict.fromkeys(labels))
    return {"labels": labels, "sold": [float(sold.get(x, 0) or 0) for x in labels],
            "collected": [float(coll.get(x, 0) or 0) for x in labels]}


def by_driver(from_date, to_date, company=None):
    rows = frappe.db.sql(
        """SELECT dp.driver, IFNULL(d.full_name, dp.driver), SUM(dp.cash_collected), COUNT(*)
           FROM `tabDelivery Proof` dp LEFT JOIN `tabDriver` d ON d.name = dp.driver
           WHERE dp.status = 'Delivered' AND DATE(dp.creation) BETWEEN %s AND %s
           GROUP BY dp.driver ORDER BY 3 DESC LIMIT 15""", (from_date, to_date))
    return {"labels": [r[1] for r in rows], "cash": [float(r[2] or 0) for r in rows], "deliveries": [int(r[3]) for r in rows]}


def by_customer(from_date, to_date, company=None):
    company = _company(company)
    rows = frappe.db.sql(
        """SELECT customer, MAX(customer_name), SUM(base_grand_total), SUM(outstanding_amount * IFNULL(conversion_rate, 1))
           FROM `tabSales Invoice` WHERE docstatus = 1 AND is_return = 0 AND company = %s AND posting_date BETWEEN %s AND %s
           GROUP BY customer ORDER BY 3 DESC LIMIT 10""", (company, from_date, to_date))
    return {"labels": [r[1] or r[0] for r in rows], "sold": [float(r[2] or 0) for r in rows],
            "outstanding": [float(r[3] or 0) for r in rows]}


def aging(company=None):
    """Outstanding receivables by days past due, as of today."""
    company = _company(company)
    rows = frappe.db.sql(
        """SELECT DATEDIFF(CURDATE(), due_date), outstanding_amount * IFNULL(conversion_rate, 1)
           FROM `tabSales Invoice` WHERE docstatus = 1 AND is_return = 0 AND company = %s AND outstanding_amount > 0""", (company,))
    vals = [0.0] * len(AGING)
    for days, amt in rows:
        days = days or 0
        for i, (_n, lo, hi) in enumerate(AGING):
            if (lo is None and days <= 0) or (lo is not None and days >= lo and (hi is None or days <= hi)):
                vals[i] += float(amt or 0)
                break
    return {"labels": [a[0] for a in AGING], "outstanding": vals}


def dashboard(from_date=None, to_date=None, company=None):
    f0, t0 = default_range()
    from_date, to_date = from_date or f0, to_date or t0
    company = _company(company)
    return {"company": company, "currency": frappe.db.get_value("Company", company, "default_currency"),
            "from_date": str(from_date), "to_date": str(to_date),
            "kpis": kpis(from_date, to_date, company), "trend": trend(from_date, to_date, company),
            "by_driver": by_driver(from_date, to_date, company), "by_customer": by_customer(from_date, to_date, company),
            "aging": aging(company)}
