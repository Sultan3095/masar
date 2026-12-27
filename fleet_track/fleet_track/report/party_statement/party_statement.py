"""Statement of account for ONE customer or ONE supplier, from the General Ledger.

Opening balance = everything posted before From Date. Then every posting in the range, with a running
balance, then the closing balance. Cancelled entries are left out. Amounts are in the company currency
(what the ledger holds). Customer: positive balance = the customer owes you. Supplier: positive balance = you owe the supplier.
Aging of what is open is on the Accounts Receivable / Accounts Payable reports that ship with ERPNext.
"""
import frappe
from frappe import _

ZERO = {"debit": 0, "credit": 0}


def _sign(party_type):
    return 1 if party_type == "Customer" else -1  # balance = (debit - credit) for customers, (credit - debit) for suppliers


def get_rows(party_type, party, company, from_date, to_date):
    sg = _sign(party_type)
    op = frappe.db.sql(
        """SELECT IFNULL(SUM(debit), 0) d, IFNULL(SUM(credit), 0) c FROM `tabGL Entry`
           WHERE party_type = %s AND party = %s AND company = %s AND is_cancelled = 0 AND posting_date < %s""",
        (party_type, party, company, from_date), as_dict=True)[0]
    opening = sg * (op.d - op.c)
    entries = frappe.db.sql(
        """SELECT posting_date, voucher_type, voucher_no, against_voucher_type, against_voucher, remarks, debit, credit
           FROM `tabGL Entry` WHERE party_type = %s AND party = %s AND company = %s AND is_cancelled = 0
             AND posting_date BETWEEN %s AND %s ORDER BY posting_date, creation""",
        (party_type, party, company, from_date, to_date), as_dict=True)
    rows = [{"posting_date": None, "voucher_type": "", "voucher_no": _("Opening balance"), "debit": 0, "credit": 0,
             "balance": opening, "remarks": ""}]
    bal = opening
    for e in entries:
        bal += sg * (e.debit - e.credit)
        rows.append({"posting_date": e.posting_date, "voucher_type": e.voucher_type, "voucher_no": e.voucher_no,
                     "against": e.against_voucher or "", "debit": e.debit, "credit": e.credit,
                     "balance": bal, "remarks": (e.remarks or "")[:140]})
    rows.append({"posting_date": None, "voucher_type": "", "voucher_no": _("Closing balance"), "debit": sum(e.debit for e in entries),
                 "credit": sum(e.credit for e in entries), "balance": bal, "remarks": ""})
    return rows, opening, bal


def make_execute(party_type):
    def execute(filters=None):
        f = frappe._dict(filters or {})
        for k in ("company", "party", "from_date", "to_date"):
            if not f.get(k):
                frappe.throw(_("{0} is required").format(_(k.replace("_", " ").title())))
        rows, opening, closing = get_rows(party_type, f.party, f.company, f.from_date, f.to_date)
        cur = frappe.db.get_value("Company", f.company, "default_currency")
        cols = [
            {"label": _("Date"), "fieldname": "posting_date", "fieldtype": "Date", "width": 100},
            {"label": _("Voucher Type"), "fieldname": "voucher_type", "fieldtype": "Data", "width": 130},
            {"label": _("Voucher"), "fieldname": "voucher_no", "fieldtype": "Data", "width": 190},
            {"label": _("Against"), "fieldname": "against", "fieldtype": "Data", "width": 160},
            {"label": _("Debit"), "fieldname": "debit", "fieldtype": "Currency", "options": cur, "width": 120},
            {"label": _("Credit"), "fieldname": "credit", "fieldtype": "Currency", "options": cur, "width": 120},
            {"label": _("Balance"), "fieldname": "balance", "fieldtype": "Currency", "options": cur, "width": 130},
            {"label": _("Remarks"), "fieldname": "remarks", "fieldtype": "Data", "width": 260},
        ]
        who = _("owes you") if party_type == "Customer" else _("you owe")
        summary = [
            {"label": _("Opening"), "value": opening, "datatype": "Currency", "currency": cur},
            {"label": _("Debits"), "value": rows[-1]["debit"], "datatype": "Currency", "currency": cur},
            {"label": _("Credits"), "value": rows[-1]["credit"], "datatype": "Currency", "currency": cur},
            {"label": _("Closing ({0})").format(who), "value": closing, "datatype": "Currency", "currency": cur,
             "indicator": "Red" if closing > 0 else "Green"},
        ]
        msg = _("Company currency ({0}). Taken from the General Ledger; cancelled entries are excluded.").format(cur)
        return cols, rows, msg, None, summary

    return execute
