import 'package:flutter/material.dart';
import 'api.dart';
import 'state.dart';
import 'theme.dart';

/// One of the Masar reports, shown plainly in the app: the same script report the desk shows.
class RepDef {
  final String name;
  final String key;
  final bool party;
  final String partyType;
  final String? groupBy;
  const RepDef(this.name, this.key, {this.party = false, this.partyType = 'Customer', this.groupBy});
}

const reps = <RepDef>[
  RepDef('Customer Statement', 'rp_cs', party: true),
  RepDef('Supplier Statement', 'rp_ss', party: true, partyType: 'Supplier'),
  RepDef('Customers and Suppliers', 'rp_csx'),
  RepDef('Monthly Revenue and Collection', 'rp_mrc'),
  RepDef('Overdue Debts', 'rp_od'),
  RepDef('Item Cost Breakdown', 'rp_icb'),
  RepDef('Driver Shift Close', 'rp_dsc', groupBy: 'Day & Driver'),
];

/// Reports that only need a date, and which date field they use.
const _toDateOnly = {'Customers and Suppliers', 'Overdue Debts'};

/// Report labels come from ERPNext in the user's ERPNext language; these keys cover the sample rows the demo build shows.
const _lblKey = {
  'Date': 'lb_date', 'Voucher': 'lb_voucher', 'Debit': 'lb_debit', 'Credit': 'lb_credit', 'Balance': 'lb_balance',
  'Invoice': 'lb_invoice', 'Customer': 'lb_customer', 'Due date': 'lb_due', 'Days late': 'lb_days_late',
  'Outstanding': 'outstanding', 'Item': 'lb_item', 'Cost center': 'lb_cc', 'Qty': 'lb_qty', 'Cost (net)': 'lb_cost',
  'Day': 'lb_day', 'Driver': 'driver', 'Deliveries': 'deliveries_n', 'Cash collected': 'lb_cash',
  'Party': 'party', 'Last posting': 'lb_last_posting', 'Opening': 'lb_opening', 'Debits': 'lb_debits',
  'Credits': 'lb_credits', 'Closing': 'lb_closing', 'Overdue total': 'lb_overdue_total',
  'Late invoices': 'lb_late_invoices', '1-30 days': 'lb_1_30', '31-60 days': 'lb_31_60', '91+ days': 'lb_91p',
  'Total cost (net)': 'lb_total_cost', 'Parties': 'lb_parties', 'Total balance': 'lb_total_balance',
};

String _lbl(String? s) {
  final k = _lblKey[s];
  return k == null ? (s ?? '') : S.t(k);
}

class ReportView extends StatefulWidget {
  const ReportView({super.key});
  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  late int idx = S.repReport.value;
  int range = 0; // 0 this month, 1 last 30 days, 2 this year
  int basis = 0; // item cost: 0 COGS (default), 1 purchase cost
  final party = TextEditingController();
  bool loading = false;
  String? error;
  Map<String, dynamic>? data;

  RepDef get rep => reps[idx];

  void _pick(int i) => S.repReport.value = i;

  void _fromNotifier() {
    final i = S.repReport.value;
    if (!mounted || i == idx) return;
    setState(() => idx = i);
    load();
  }

  @override
  void initState() {
    super.initState();
    S.repReport.addListener(_fromNotifier);
    load();
  }

  @override
  void dispose() {
    S.repReport.removeListener(_fromNotifier);
    party.dispose();
    super.dispose();
  }

  static String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, String> filters() {
    final now = DateTime.now();
    final today = _iso(now);
    final from = range == 1
        ? _iso(now.subtract(const Duration(days: 30)))
        : range == 2
            ? _iso(DateTime(now.year, 1, 1))
            : _iso(DateTime(now.year, now.month, 1));
    final f = <String, String>{};
    if (rep.name == 'Customer Statement' || rep.name == 'Supplier Statement') {
      f['party'] = party.text.trim();
      f['from_date'] = from;
      f['to_date'] = today;
    } else if (_toDateOnly.contains(rep.name)) {
      f['to_date'] = today;
      if (rep.name == 'Customers and Suppliers') f['party_type'] = 'Customer';
      if (rep.name == 'Overdue Debts') f['as_of'] = today;
    } else if (rep.name == 'Driver Shift Close') {
      f['from_date'] = from;
      f['to_date'] = today;
      f['group_by'] = rep.groupBy ?? 'Day & Driver';
    } else {
      f['from_date'] = from;
      f['to_date'] = today;
      if (rep.name == 'Item Cost Breakdown') f['cost_basis'] = basis == 0 ? 'COGS' : 'Purchase Cost';
    }
    return f;
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      data = kDemo ? _demo() : await S.api.runReport(rep.name, filters());
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  String _money(dynamic v) {
    final n = (v is num) ? v : num.tryParse('$v');
    if (n == null) return '$v';
    final s = n.abs().toStringAsFixed(2).replaceAllMapped(RegExp(r'^(\d+)(\.)'), (m) => '${m[1]}${m[2]}');
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    final body = '$whole.${parts.length > 1 ? parts[1] : '00'}';
    final sign = n < 0 ? '-' : '';
    return S.lang == 'ar' ? '$sign$body ${S.t('egp')}' : '${S.t('egp')} $sign$body';
  }

  bool _isMoney(String? type) => type == 'Currency';

  String _cell(Map col, dynamic v) {
    if (v == null || '$v'.isEmpty) return '';
    if (_isMoney(col['fieldtype'] as String?)) return _money(v);
    if (col['fieldtype'] == 'Percent') return '${(v is num ? v : num.tryParse('$v') ?? 0).toStringAsFixed(1)}%';
    return '$v';
  }

  Widget _chip(String label, bool on, VoidCallback onTap) =>
      ChoiceChip(label: Text(label), selected: on, onSelected: (_) => onTap());

  @override
  Widget build(BuildContext c) {
    final cols = (data?['columns'] as List<dynamic>?)?.cast<Map>() ?? const <Map>[];
    final rows = (data?['rows'] as List<dynamic>?)?.cast<Map>() ?? const <Map>[];
    final summary = (data?['summary'] as List<dynamic>?)?.cast<Map>() ?? const <Map>[];
    return ListView(padding: const EdgeInsets.all(18), children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < reps.length; i++)
          _chip(S.t(reps[i].key), i == idx, () => _pick(i)),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (!_toDateOnly.contains(rep.name)) ...[
          _chip(S.t('this_month'), range == 0, () { range = 0; load(); }),
          _chip(S.t('last30'), range == 1, () { range = 1; load(); }),
          _chip(S.t('this_year'), range == 2, () { range = 2; load(); }),
        ],
        if (rep.name == 'Item Cost Breakdown') ...[
          _chip(S.t('basis_cogs'), basis == 0, () { basis = 0; load(); }),
          _chip(S.t('basis_purchase'), basis == 1, () { basis = 1; load(); }),
        ],
        if (rep.party)
          SizedBox(
            width: 190,
            height: 40,
            child: TextField(
              controller: party,
              onSubmitted: (_) => load(),
              decoration: InputDecoration(
                isDense: true,
                labelText: S.t('party'),
                labelStyle: const TextStyle(fontSize: 12),
                border: const OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
        if (rep.party) _chip(S.t('run'), false, load),
      ]),
      const SizedBox(height: 14),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())),
      if (error != null) Panel(child: Text('${S.t('load_err')}: $error', style: const TextStyle(color: C.red))),
      if (!loading && error == null) ...[
        if (summary.isNotEmpty)
          Panel(
            child: Column(children: [
              for (final s in summary)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: Text(_lbl('${s['label']}'), style: const TextStyle(color: C.sub, fontSize: 13))),
                    Text(
                      s['datatype'] == 'Currency' ? _money(s['value']) : '${s['value']}',
                      style: TextStyle(fontWeight: FontWeight.w800, color: s['indicator'] == 'Red' ? C.red : C.text),
                    ),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: 10),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(S.t('no_data')))),
        if (rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('${rows.length} ${S.t('rows_n')}', style: const TextStyle(color: C.sub, fontSize: 12)),
          ),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final col in cols)
                  if (_cell(col, r[col['fieldname']]).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1.5),
                      child: Row(children: [
                        Expanded(child: Text(_lbl('${col['label']}'), style: const TextStyle(color: C.sub, fontSize: 12))),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _cell(col, r[col['fieldname']]),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _isMoney(col['fieldtype'] as String?) ? FontWeight.w800 : FontWeight.w600,
                              color: _isMoney(col['fieldtype'] as String?) ? C.text : C.text,
                            ),
                          ),
                        ),
                      ]),
                    ),
              ]),
            ),
          ),
      ],
    ]);
  }

  /// Sample rows so the screen can be shown without a server (demo build only).
  Map<String, dynamic> _demo() {
    switch (rep.name) {
      case 'Customer Statement':
        return {
          'columns': [
            {'label': 'Date', 'fieldname': 'posting_date', 'fieldtype': 'Date'},
            {'label': 'Voucher', 'fieldname': 'voucher_no', 'fieldtype': 'Data'},
            {'label': 'Debit', 'fieldname': 'debit', 'fieldtype': 'Currency'},
            {'label': 'Credit', 'fieldname': 'credit', 'fieldtype': 'Currency'},
            {'label': 'Balance', 'fieldname': 'balance', 'fieldtype': 'Currency'},
          ],
          'rows': [
            {'posting_date': '2026-11-01', 'voucher_no': 'ACC-SINV-2026-00001', 'debit': 10000.0, 'credit': 0.0, 'balance': 10000.0},
            {'posting_date': '2026-11-08', 'voucher_no': 'ACC-PAY-2026-00001', 'debit': 0.0, 'credit': 4500.0, 'balance': 5500.0},
            {'posting_date': '2026-11-15', 'voucher_no': 'ACC-SINV-2026-00003', 'debit': 2000.0, 'credit': 0.0, 'balance': 7500.0},
            {'posting_date': '2026-11-22', 'voucher_no': 'ACC-PAY-2026-00004', 'debit': 0.0, 'credit': 700.0, 'balance': 6800.0},
          ],
          'summary': [
            {'label': 'Opening', 'value': 0.0, 'datatype': 'Currency'},
            {'label': 'Debits', 'value': 12000.0, 'datatype': 'Currency'},
            {'label': 'Credits', 'value': 5200.0, 'datatype': 'Currency'},
            {'label': 'Closing', 'value': 6800.0, 'datatype': 'Currency', 'indicator': 'Red'},
          ],
        };
      case 'Overdue Debts':
        return {
          'columns': [
            {'label': 'Invoice', 'fieldname': 'invoice', 'fieldtype': 'Data'},
            {'label': 'Customer', 'fieldname': 'customer_name', 'fieldtype': 'Data'},
            {'label': 'Due date', 'fieldname': 'due_date', 'fieldtype': 'Date'},
            {'label': 'Days late', 'fieldname': 'days_late', 'fieldtype': 'Int'},
            {'label': 'Outstanding', 'fieldname': 'outstanding', 'fieldtype': 'Currency'},
          ],
          'rows': [
            {'invoice': 'ACC-SINV-2026-00003', 'customer_name': 'Al-Nour Supermarket', 'due_date': '2026-10-02', 'days_late': 56, 'outstanding': 5500.0},
            {'invoice': 'ACC-SINV-2026-00005', 'customer_name': 'Al-Amal Store', 'due_date': '2026-11-10', 'days_late': 17, 'outstanding': 4000.0},
            {'invoice': 'ACC-SINV-2026-00006', 'customer_name': 'Al-Nour Supermarket', 'due_date': '2026-09-05', 'days_late': 83, 'outstanding': 2000.0},
          ],
          'summary': [
            {'label': 'Overdue total', 'value': 11500.0, 'datatype': 'Currency', 'indicator': 'Red'},
            {'label': 'Late invoices', 'value': 3, 'datatype': 'Int'},
            {'label': '1-30 days', 'value': 4000.0, 'datatype': 'Currency'},
            {'label': '31-60 days', 'value': 5500.0, 'datatype': 'Currency'},
            {'label': '91+ days', 'value': 2000.0, 'datatype': 'Currency'},
          ],
        };
      case 'Item Cost Breakdown':
        if (basis == 1) {
          return {
            'columns': [
              {'label': 'Item', 'fieldname': 'item_code', 'fieldtype': 'Data'},
              {'label': 'Cost center', 'fieldname': 'cost_center', 'fieldtype': 'Data'},
              {'label': 'Qty', 'fieldname': 'qty', 'fieldtype': 'Float'},
              {'label': 'Cost (net)', 'fieldname': 'cost', 'fieldtype': 'Currency'},
            ],
            'rows': [
              {'item_code': 'MASAR-TEST-ITEM', 'cost_center': 'Masar Fleet CC - MT', 'qty': 40.0, 'cost': 12000.0},
            ],
            'summary': [
              {'label': 'Total cost (net)', 'value': 12000.0, 'datatype': 'Currency'},
            ],
          };
        }
        return {
          'columns': [
            {'label': 'Item', 'fieldname': 'item_code', 'fieldtype': 'Data'},
            {'label': 'Cost center', 'fieldname': 'cost_center', 'fieldtype': 'Data'},
            {'label': 'Qty', 'fieldname': 'qty', 'fieldtype': 'Float'},
            {'label': 'Cost (net)', 'fieldname': 'cost', 'fieldtype': 'Currency'},
          ],
          'rows': [
            {'item_code': 'MASAR-TEST-ITEM', 'cost_center': 'Masar Fleet CC - MT', 'qty': 2.0, 'cost': 600.0},
            {'item_code': 'PACK-01', 'cost_center': 'Masar Fleet CC - MT', 'qty': 40.0, 'cost': 1250.0},
          ],
          'summary': [
            {'label': 'Total cost (net)', 'value': 1850.0, 'datatype': 'Currency'},
          ],
        };
      case 'Driver Shift Close':
        return {
          'columns': [
            {'label': 'Day', 'fieldname': 'day', 'fieldtype': 'Data'},
            {'label': 'Driver', 'fieldname': 'driver_name', 'fieldtype': 'Data'},
            {'label': 'Deliveries', 'fieldname': 'deliveries', 'fieldtype': 'Int'},
            {'label': 'Cash collected', 'fieldname': 'cash', 'fieldtype': 'Currency'},
          ],
          'rows': [
            {'day': '2026-11-27', 'driver_name': 'Ahmed', 'deliveries': 4, 'cash': 375.0},
            {'day': '2026-11-27', 'driver_name': 'Mohamed', 'deliveries': 3, 'cash': 240.0},
          ],
          'summary': [
            {'label': 'Cash collected', 'value': 615.0, 'datatype': 'Currency'},
          ],
        };
      default:
        return {
          'columns': [
            {'label': 'Customer', 'fieldname': 'party', 'fieldtype': 'Data'},
            {'label': 'Balance', 'fieldname': 'balance', 'fieldtype': 'Currency'},
            {'label': 'Last posting', 'fieldname': 'last_posting', 'fieldtype': 'Date'},
          ],
          'rows': [
            {'party': 'Al-Nour Supermarket', 'balance': 10800.0, 'last_posting': '2026-11-22'},
            {'party': 'Al-Amal Store', 'balance': 5000.0, 'last_posting': '2026-11-20'},
          ],
          'summary': [
            {'label': 'Parties', 'value': 2, 'datatype': 'Int'},
            {'label': 'Total balance', 'value': 15800.0, 'datatype': 'Currency'},
          ],
        };
    }
  }
}
