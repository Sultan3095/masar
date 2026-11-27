"""IFRS 16 lease schedule for ONE lease with fixed, equal payments.

Not covered (needs an accountant): variable payments, index changes, modifications,
extension/termination options, short-term and low-value exemptions, deferred tax, disclosures.
"""
import frappe
from frappe import _
from frappe.utils import add_months, flt


def build_schedule(payment, periods, payments_per_year, annual_rate, advance=False,
                   initial_direct_costs=0, incentives=0):
    """Return (rows, initial_liability, rou_cost). Plain math, no database."""
    r = (annual_rate / 100.0) / payments_per_year
    if r == 0:
        pv = payment * periods
    else:
        pv = payment * (1 - (1 + r) ** -periods) / r
        if advance:
            pv *= (1 + r)
    rou_cost = pv + initial_direct_costs - incentives
    dep = rou_cost / periods
    liability = pv
    rows = []
    rou_nbv = rou_cost
    for i in range(1, periods + 1):
        opening = liability
        if advance:
            liability -= payment
            interest = liability * r
            liability += interest
        else:
            interest = opening * r
            liability = opening + interest - payment
        rou_nbv -= dep
        rows.append({"period": i, "opening": opening, "interest": interest, "payment": payment,
                     "closing": 0.0 if abs(liability) < 0.005 else liability,
                     "depreciation": dep, "rou_nbv": 0.0 if abs(rou_nbv) < 0.005 else rou_nbv})
        if abs(liability) < 0.005:
            liability = 0.0
    return rows, pv, rou_cost


def execute(filters=None):
    f = frappe._dict(filters or {})
    for k in ("payment", "periods", "payments_per_year", "annual_rate", "start_date"):
        if f.get(k) in (None, ""):
            frappe.throw(_("{0} is required").format(k))
    ppy = int(f.payments_per_year)
    periods = int(f.periods)
    if periods < 1 or ppy not in (1, 2, 4, 12) or flt(f.payment) <= 0:
        frappe.throw(_("Check the payment, number of payments and payments per year"))
    advance = f.get("timing") == "Start of period"
    rows, pv, rou_cost = build_schedule(flt(f.payment), periods, ppy, flt(f.annual_rate), advance,
                                        flt(f.get("initial_direct_costs")), flt(f.get("incentives")))
    step = 12 // ppy
    for r in rows:
        off = (r["period"] - 1) * step
        r["date"] = add_months(f.start_date, off if advance else off + step)
    cols = [
        {"label": _("Period"), "fieldname": "period", "fieldtype": "Int", "width": 70},
        {"label": _("Date"), "fieldname": "date", "fieldtype": "Date", "width": 100},
        {"label": _("Opening Liability"), "fieldname": "opening", "fieldtype": "Currency", "width": 130},
        {"label": _("Interest Expense"), "fieldname": "interest", "fieldtype": "Currency", "width": 120},
        {"label": _("Payment"), "fieldname": "payment", "fieldtype": "Currency", "width": 110},
        {"label": _("Closing Liability"), "fieldname": "closing", "fieldtype": "Currency", "width": 130},
        {"label": _("ROU Depreciation"), "fieldname": "depreciation", "fieldtype": "Currency", "width": 130},
        {"label": _("ROU Net Book Value"), "fieldname": "rou_nbv", "fieldtype": "Currency", "width": 140},
    ]
    msg = _("Initial lease liability: {0}. Right-of-use asset at commencement: {1}. Straight-line depreciation over the lease term.").format(
        frappe.format(pv, {"fieldtype": "Currency"}), frappe.format(rou_cost, {"fieldtype": "Currency"}))
    return cols, rows, msg
