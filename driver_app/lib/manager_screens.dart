import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'api.dart';
import 'charts.dart';
import 'driver_screens.dart';
import 'report_view.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

Color dColor(String s) => {'moving': C.green, 'stopped': C.amber, 'offline': C.red}[s]!;

class ManagerHome extends StatefulWidget {
  const ManagerHome({super.key});
  @override
  State<ManagerHome> createState() => _ManagerHomeState();
}

class _ManagerHomeState extends State<ManagerHome> {
  @override
  void initState() { super.initState(); S.addListener(_r); S.mgrTab.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); S.mgrTab.removeListener(_r); S.stopTick(); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    final tab = S.mgrTab.value;
    final pages = [const _Overview(), const _LiveMap(), const _Team(), const _Routes(), const _Reports()];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Text(S.t('app'), style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(width: 10), if (kDemo) Chip2(S.t('sample'), C.amber)]),
        actions: [if (!kDemo) IconButton(tooltip: S.t('signout'), icon: const Icon(Icons.logout_rounded, color: C.sub), onPressed: () async { await S.signOut(); if (context.mounted) Navigator.of(context).pushReplacement(softRoute(const Login())); }), TextButton(onPressed: S.toggleLang, child: Text(S.t('lang'), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w700)))],
      ),
      body: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab])),
      bottomNavigationBar: NavigationBar(
        backgroundColor: C.surface,
        selectedIndex: tab,
        onDestinationSelected: (i) => S.mgrTab.value = i,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dashboard_rounded), label: S.t('overview')),
          NavigationDestination(icon: const Icon(Icons.map_rounded), label: S.t('live_map')),
          NavigationDestination(icon: const Icon(Icons.groups_rounded), label: S.t('team')),
          NavigationDestination(icon: const Icon(Icons.alt_route_rounded), label: S.t('routes')),
          NavigationDestination(icon: const Icon(Icons.assessment_rounded), label: S.t('reports')),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Widget value;
  final String label;
  const _Kpi(this.icon, this.color, this.value, this.label);
  @override
  Widget build(BuildContext c) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color),
          const SizedBox(height: 10),
          value,
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: C.sub, fontSize: 13)),
        ]),
      );
}

class _Overview extends StatelessWidget {
  const _Overview();
  @override
  Widget build(BuildContext c) {
    const big = TextStyle(fontSize: 30, fontWeight: FontWeight.w800);
    return ListView(padding: const EdgeInsets.all(18), children: [
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.05,
        children: [
          _Kpi(Icons.local_shipping_rounded, C.teal, CountUp(kDemo ? 18 : ((S.kpi['drivers_active'] ?? 0) as num).toDouble(), style: big), S.t('active')),
          _Kpi(Icons.inventory_2_rounded, C.green, kDemo ? const CountUp(142, suffix: '/180', style: big) : CountUp(((S.kpi['delivered'] ?? 0) as num).toDouble(), style: big), S.t('deliveries')),
          _Kpi(Icons.schedule_rounded, C.amber, kDemo ? const CountUp(94, suffix: '%', style: big) : CountUp(((S.kpi['failed'] ?? 0) as num).toDouble(), style: big), kDemo ? S.t('on_time') : 'Failed'),
          _Kpi(Icons.payments_rounded, C.teal, CountUp(kDemo ? 48300 : ((S.kpi['cash_collected'] ?? 0) as num).toDouble(), style: big), '${S.t('cash_today')} (${S.t('egp')})'),
        ],
      ),
      const SizedBox(height: 18),
      Text(S.t('alerts'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      if (!kDemo) for (final a in S.alertList)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(child: Row(children: [Icon(a['type'] == 'offline' ? Icons.signal_wifi_off_rounded : Icons.pause_circle_rounded, color: C.red), const SizedBox(width: 12), Expanded(child: Text('${a['driver']}: ${S.t('a_${a['type']}')} ${a['minutes']} ${S.t('min')}'))])),
        ),
      if (kDemo) for (final a in [['a1', C.amber, Icons.pause_circle_rounded], ['a2', C.red, Icons.alt_route_rounded], ['a3', C.red, Icons.signal_wifi_off_rounded]])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(child: Row(children: [Icon(a[2] as IconData, color: a[1] as Color), const SizedBox(width: 12), Expanded(child: Text(S.t(a[0] as String)))])),
        ),
    ]);
  }
}

class _LiveMap extends StatelessWidget {
  const _LiveMap();
  @override
  Widget build(BuildContext c) => Stack(children: [
        FlutterMap(
          options: const MapOptions(initialCenter: LatLng(30.05, 31.30), initialZoom: 10.5),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.fleettrack.fleet_driver'),
            MarkerLayer(markers: [
              for (final d in S.drivers)
                Marker(
                  point: d.pos, width: 70, height: 56,
                  child: Column(children: [
                    Icon(Icons.local_shipping_rounded, color: dColor(d.state), size: 30),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 5), decoration: BoxDecoration(color: C.bg.withOpacity(0.85), borderRadius: BorderRadius.circular(8)), child: Text(d.name, style: const TextStyle(fontSize: 11, color: Colors.white))),
                  ]),
                ),
            ]),
          ],
        ),
        Positioned(
          left: 14, right: 14, top: 12,
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (final k in ['moving', 'stopped', 'offline'])
                Row(children: [Icon(Icons.circle, size: 11, color: dColor(k)), const SizedBox(width: 6), Text('${S.drivers.where((d) => d.state == k).length} ${S.t(k)}', style: const TextStyle(fontSize: 13))]),
            ]),
          ),
        ),
      ]);
}

String _hm(dynamic iso) {
  final t = '$iso';
  return t.length >= 16 ? t.substring(11, 16) : '';
}

Color tColor(String s) => {'moving': C.green, 'stopped': C.amber, 'offline': C.red, 'no_signal': C.sub}[s] ?? C.sub;

/// Today's team: every driver with a trace today — shift state, live signal, planned stops, deliveries and cash.
class _Team extends StatefulWidget {
  const _Team();
  @override
  State<_Team> createState() => _TeamState();
}

class _TeamState extends State<_Team> {
  @override
  void initState() {
    super.initState();
    S.addListener(_r);
    if (S.teamRows.isEmpty) S.loadTeamToday();
  }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    final rows = S.teamRows;
    if (rows.isEmpty) return Center(child: Text(S.t('no_data'), style: const TextStyle(color: C.sub)));
    final onShift = rows.where((r) => r['shift_status'] == 'Open').length;
    return ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        Chip2('$onShift ${S.t('on_shift')}', C.green),
        const SizedBox(width: 8),
        Chip2('${rows.length - onShift} ${S.t('no_shift')}', C.sub),
      ]),
      const SizedBox(height: 12),
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            child: Row(children: [
              CircleAvatar(
                backgroundColor: tColor('${r['state']}').withOpacity(0.2),
                child: Text('${r['driver_name']}'.isEmpty ? '?' : '${r['driver_name']}'.substring(0, 1),
                    style: TextStyle(color: tColor('${r['state']}'), fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['driver_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  r['shift_status'] == 'Open'
                      ? '${S.t('shift_open_since')} ${_hm(r['shift_start'])}'
                      : (r['shift_status'] == 'None' ? S.t('no_shift') : '${S.t('shift_done')} • ${_hm(r['shift_start'])}'),
                  style: const TextStyle(color: C.sub, fontSize: 13),
                ),
                const SizedBox(height: 3),
                Text(
                  '${r['delivered']} ${S.t('delivered_of')} ${r['planned']} • ${_fmt(r['cash'])} ${S.t('egp')}${(r['failed'] as num) > 0 ? ' • ${r['failed']} ${S.t('failed')}' : ''}',
                  style: const TextStyle(color: C.sub, fontSize: 13),
                ),
              ])),
              Chip2(S.t('${r['state']}'), tColor('${r['state']}')),
            ]),
          ),
        ),
    ]);
  }
}

String _isoDay(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Routes & visits: one day per driver — the route polyline on the map and every visit with its result.
class _Routes extends StatefulWidget {
  const _Routes();
  @override
  State<_Routes> createState() => _RoutesState();
}

class _RoutesState extends State<_Routes> {
  String day = _isoDay(DateTime.now());
  @override
  void initState() {
    super.initState();
    S.addListener(_r);
    S.loadRoutesVisits(day);
  }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); super.dispose(); }

  void _pick(String d) {
    setState(() => day = d);
    S.loadRoutesVisits(d);
  }

  @override
  Widget build(BuildContext c) {
    final rows = S.routesByDay[day];
    return ListView(padding: const EdgeInsets.all(18), children: [
      Wrap(spacing: 8, children: [
        ChoiceChip(label: Text(S.t('rep_today')), selected: day == _isoDay(DateTime.now()), onSelected: (_) => _pick(_isoDay(DateTime.now()))),
        ChoiceChip(label: Text(S.t('yesterday')), selected: day == _isoDay(DateTime.now().subtract(const Duration(days: 1))), onSelected: (_) => _pick(_isoDay(DateTime.now().subtract(const Duration(days: 1))))),
      ]),
      const SizedBox(height: 14),
      if (rows == null) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())),
      if (rows != null && rows.isEmpty) Center(child: Text(S.t('no_data'), style: const TextStyle(color: C.sub))),
      if (rows != null)
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Pressable(
              onTap: () => Navigator.of(c).push(softRoute(RouteDayView(r as Map<String, dynamic>, day))),
              child: Panel(
                child: Row(children: [
                  CircleAvatar(
                    backgroundColor: C.teal.withOpacity(0.18),
                    child: Text('${r['driver_name']}'.isEmpty ? '?' : '${r['driver_name']}'.substring(0, 1),
                        style: const TextStyle(color: C.teal, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r['driver_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      '${r['distance_km']} ${S.t('km')} • ${(r['points'] as List).length} ${S.t('pts_n')} • ${(r['visits'] as List).length} ${S.t('visits_n')}',
                      style: const TextStyle(color: C.sub, fontSize: 13),
                    ),
                  ])),
                  const Icon(Icons.chevron_right_rounded, color: C.sub),
                ]),
              ),
            ),
          ),
    ]);
  }
}

Color vColor(String s) => {'Delivered': C.green, 'Failed': C.red, 'Arrived': C.amber}[s] ?? C.sub;
String vLabel(String s) => S.t({'Delivered': 'delivered', 'Failed': 'failed', 'Arrived': 'arrived'}[s] ?? s);

/// One driver's day: the route on the map above, the visits listed below.
class RouteDayView extends StatelessWidget {
  final Map<String, dynamic> row;
  final String day;
  const RouteDayView(this.row, this.day, {super.key});
  @override
  Widget build(BuildContext c) {
    final pts = [for (final p in (row['points'] as List)) LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble())];
    final visits = row['visits'] as List;
    final center = pts.isNotEmpty ? pts[pts.length ~/ 2] : const LatLng(30.05, 31.30);
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text('${row['driver_name']} • $day')),
      body: Column(children: [
        SizedBox(
          height: MediaQuery.of(c).size.height * 0.45,
          child: FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: 12),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.fleettrack.fleet_driver'),
              if (pts.length >= 2) PolylineLayer(polylines: [Polyline(points: pts, strokeWidth: 5, color: C.teal)]),
              MarkerLayer(markers: [
                if (pts.isNotEmpty)
                  Marker(point: pts.first, width: 34, height: 34, child: const Icon(Icons.play_circle_filled_rounded, color: C.teal, size: 30)),
                for (final v in visits)
                  if (v['latitude'] != null && v['longitude'] != null)
                    Marker(
                      point: LatLng((v['latitude'] as num).toDouble(), (v['longitude'] as num).toDouble()),
                      width: 34, height: 34,
                      child: Icon(
                        v['status'] == 'Delivered' ? Icons.check_circle_rounded : v['status'] == 'Failed' ? Icons.cancel_rounded : Icons.flag_rounded,
                        color: vColor('${v['status']}'), size: 28,
                      ),
                    ),
              ]),
            ]),
          ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(18), children: [
            Row(children: [
              Chip2('${row['distance_km']} ${S.t('km')}', C.teal),
              const SizedBox(width: 8),
              Chip2('${visits.length} ${S.t('visits_n')}', C.amber),
            ]),
            const SizedBox(height: 12),
            if (visits.isEmpty) Center(child: Text(S.t('no_data'), style: const TextStyle(color: C.sub))),
            for (final v in visits)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: Row(children: [
                    Icon(
                      v['status'] == 'Delivered' ? Icons.check_circle_rounded : v['status'] == 'Failed' ? Icons.cancel_rounded : Icons.flag_rounded,
                      color: vColor('${v['status']}'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${v['customer_name'] ?? v['delivery_note'] ?? ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(
                        '${_hm(v['creation'])}${((v['cash_collected'] ?? 0) as num) > 0 ? ' • ${_fmt(v['cash_collected'])} ${S.t('egp')}' : ''}${(v['failure_reason'] ?? '') != '' ? ' • ${v['failure_reason']}' : ''}',
                        style: const TextStyle(color: C.sub, fontSize: 13),
                      ),
                    ])),
                    Chip2(vLabel('${v['status']}'), vColor('${v['status']}')),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

String _fmt(dynamic v) {
  final n = ((v ?? 0) as num).toDouble();
  final neg = n < 0;
  final s = n.abs().toStringAsFixed(2);
  final parts = s.split('.');
  final b = StringBuffer();
  for (var i = 0; i < parts[0].length; i++) {
    if (i > 0 && (parts[0].length - i) % 3 == 0) b.write(',');
    b.write(parts[0][i]);
  }
  return '${neg ? '-' : ''}$b.${parts[1]}';
}

String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _Reports extends StatefulWidget {
  const _Reports();
  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  bool byInvoice = false;
  bool shift = false;
  bool dashMode = true;
  bool more = false;
  String shiftGroup = 'Shift & Customer';
  int rangeDays = 1; // 1 = today, 7 = last 7 days, 0 = this month
  bool monthOnly = true;
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  final sc = ScrollController();
  void _mode() {
    final m = S.repMode.value;
    setState(() { dashMode = m == 0; shift = m == 2; more = m == 3; });
    if (m == 1 || m == 2) load();
  }
  void _scroll() { if (sc.hasClients) sc.animateTo(S.repScroll.value, duration: const Duration(milliseconds: 900), curve: Curves.easeInOut); }
  @override
  void initState() { super.initState(); S.repMode.addListener(_mode); S.repScroll.addListener(_scroll); load(); }
  @override
  void dispose() { S.repMode.removeListener(_mode); S.repScroll.removeListener(_scroll); sc.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      if (kDemo) {
        data = shift ? _demoShift() : _demoReport(byInvoice);
      } else {
        final now = DateTime.now();
        final from = shift
            ? (rangeDays == 0 ? DateTime(now.year, now.month, 1) : DateTime(now.year, now.month, now.day).subtract(Duration(days: rangeDays - 1)))
            : (monthOnly ? DateTime(now.year, now.month, 1) : DateTime(now.year, now.month, now.day));
        data = shift ? await S.api.shiftClose(_iso(from), _iso(now), shiftGroup) : await S.api.salesVsCollected(_iso(from), _iso(now), byInvoice ? 'Invoice' : 'Customer');
      }
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Color _sc(String st) => st == 'Paid' ? C.green : (st == 'Unpaid' ? C.red : C.amber);
  String _sl(String st) => S.t({'Paid': 'paid', 'Partly Paid': 'partly', 'Unpaid': 'unpaid'}[st] ?? st);

  Widget _toggle(String a, String b, bool first, void Function(bool) on) => Row(children: [
        ChoiceChip(label: Text(S.t(a)), selected: first, onSelected: (_) { on(true); load(); }),
        const SizedBox(width: 8),
        ChoiceChip(label: Text(S.t(b)), selected: !first, onSelected: (_) { on(false); load(); }),
      ]);

  Widget _kv(String k, dynamic v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(k, style: const TextStyle(color: C.sub, fontSize: 13))), Text(_fmt(v), style: TextStyle(fontWeight: FontWeight.w700, color: color))]),
      );

  Widget _modes() => Wrap(spacing: 8, runSpacing: 8, children: [
        ChoiceChip(label: Text(S.t('dash')), selected: dashMode, onSelected: (_) => setState(() { dashMode = true; more = false; })),
        ChoiceChip(label: Text(S.t('rep_sales')), selected: !dashMode && !shift && !more, onSelected: (_) { setState(() => more = false); dashMode = false; shift = false; load(); }),
        ChoiceChip(label: Text(S.t('rep_shift')), selected: !dashMode && shift && !more, onSelected: (_) { setState(() => more = false); dashMode = false; shift = true; load(); }),
        ChoiceChip(label: Text(S.t('rep_more')), selected: more, onSelected: (_) => setState(() { more = true; dashMode = false; shift = false; })),
      ]);

  @override
  Widget build(BuildContext c) {
    if (more) {
      return Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 0), child: _modes()),
        const Expanded(child: ReportView()),
      ]);
    }
    if (dashMode) return ListView(controller: sc, padding: const EdgeInsets.all(18), children: [_modes(), const SizedBox(height: 14), const _DashView()]);
    final rows = (data?['rows'] as List<dynamic>?) ?? [];
    return ListView(controller: sc, padding: const EdgeInsets.all(18), children: [
      _modes(),
      const SizedBox(height: 10),
      Wrap(spacing: 14, runSpacing: 6, children: [
        if (!shift) _toggle('by_customer', 'by_invoice', !byInvoice, (v) => byInvoice = !v),
        if (!shift) _toggle('this_month', 'rep_today', monthOnly, (v) => monthOnly = v),
        if (shift) Wrap(spacing: 8, children: [
          for (final g in const [['Shift & Customer', 'g_sc'], ['Shift', 'g_s'], ['Day', 'g_d'], ['Driver', 'g_dr'], ['Customer', 'g_c'], ['Driver & Customer', 'g_drc'], ['Day & Driver', 'g_dd']])
            ChoiceChip(label: Text(S.t(g[1])), selected: shiftGroup == g[0], onSelected: (_) { shiftGroup = g[0]; load(); }),
        ]),
        if (shift) Wrap(spacing: 8, children: [
          for (final r in const [[1, 'r_today'], [7, 'r_7'], [0, 'r_month']])
            ChoiceChip(label: Text(S.t('${r[1]}')), selected: rangeDays == r[0], onSelected: (_) { rangeDays = r[0] as int; load(); }),
        ]),
      ]),
      const SizedBox(height: 14),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())),
      if (error != null) Panel(child: Text('${S.t('load_err')}: $error', style: const TextStyle(color: C.red))),
      if (!loading && error == null && data != null && shift) ..._shiftView(),
      if (!loading && error == null && data != null && !shift) ...[
        Panel(child: Column(children: [
          _kv(S.t('sold'), data!['total_sold']),
          _kv(S.t('collected_pe'), data!['total_collected'], color: C.green),
          _kv(S.t('deductions'), data!['total_deductions']),
          _kv(S.t('outstanding'), data!['total_outstanding'], color: C.amber),
        ])),
        if (data!['note'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${data!['note']}', style: const TextStyle(color: C.sub, fontSize: 12))),
        const SizedBox(height: 10),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(S.t('no_data')))),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: byInvoice ? () => _openTrace('${r['invoice']}') : null,
              child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(byInvoice ? '${r['invoice']}' : '${r['customer_name'] ?? r['customer']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  if ((r['status'] ?? '') != '') Chip2(_sl('${r['status']}'), _sc('${r['status']}')),
                ]),
                if (byInvoice) Text('${r['customer_name'] ?? r['customer']}', style: const TextStyle(color: C.sub, fontSize: 13)),
                const SizedBox(height: 8),
                _kv(S.t('sold'), r['sold']),
                _kv(S.t('collected_pe'), r['collected'], color: C.green),
                if (((r['deductions'] ?? 0) as num) != 0) _kv(S.t('deductions'), r['deductions']),
                _kv(S.t('outstanding'), r['outstanding'], color: C.amber),
                if (!byInvoice && ((r['advances'] ?? 0) as num) > 0) _kv(S.t('advances'), r['advances']),
                if (byInvoice && '${r['drivers'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${S.t('driver')}: ${r['drivers']}  •  ${r['delivery_status'] ?? ''}', style: const TextStyle(color: C.sub, fontSize: 12))),
              ])),
            ),
          ),
      ],
    ]);
  }

  List<Widget> _shiftView() {
    final rows = (data!['rows'] as List<dynamic>);
    String title(Map r) {
      final p = <String>[];
      if ('${r['shift'] ?? ''}'.isNotEmpty) p.add('${r['shift']}${'${r['shift_status'] ?? ''}'.isNotEmpty ? ' (${r['shift_status']})' : ''}');
      if ('${r['day'] ?? ''}'.isNotEmpty) p.add('${r['day']}');
      if ('${r['driver_name'] ?? ''}'.isNotEmpty) p.add('${r['driver_name']}');
      if ('${r['customer_name'] ?? ''}'.isNotEmpty) p.add('${r['customer_name']}');
      return p.join(' • ');
    }
    return [
      Panel(child: _kv(S.t('collected_pe'), data!['grand_total'], color: C.green)),
      const SizedBox(height: 10),
      if (rows.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(S.t('no_data')))),
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title(r as Map), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
              Text(_fmt(r['cash']), style: const TextStyle(fontWeight: FontWeight.w800, color: C.green)),
            ]),
            Text('${r['deliveries']} ${S.t('deliveries_n')}', style: const TextStyle(color: C.sub, fontSize: 12)),
            if ('${r['payment_entries'] ?? ''}'.isNotEmpty || '${r['entry_status'] ?? ''}'.isNotEmpty)
              Text('${S.t('entries')}: ${r['payment_entries']}  •  ${r['entry_status']}', style: const TextStyle(color: C.sub, fontSize: 12)),
          ])),
        ),
    ];
  }

  Future<void> _openTrace(String inv) async {
    Map<String, dynamic>? t;
    String? err;
    try {
      t = kDemo ? _demoTrace(inv) : await S.api.invoiceTrace(inv);
    } catch (e) {
      err = '$e';
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: C.surface,
      builder: (_) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.7, maxChildSize: 0.95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.all(20), children: [
          Text(inv, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          if (err != null) Text('${S.t('load_err')}: $err', style: const TextStyle(color: C.red)),
          if (t != null) ...[
            const SizedBox(height: 12),
            Text(S.t('payments'), style: const TextStyle(fontWeight: FontWeight.w800)),
            if ((t['payments'] as List).isEmpty) Text(S.t('no_data'), style: const TextStyle(color: C.sub)),
            for (final p in (t['payments'] as List)) _kv('${p['name']}  ${p['posting_date']}', p['allocated_amount']),
            for (final cn in (t['credit_notes'] as List)) _kv('${cn['name']}', cn['base_grand_total']),
            const SizedBox(height: 12),
            Text(S.t('deliveries_h'), style: const TextStyle(fontWeight: FontWeight.w800)),
            if ((t['deliveries'] as List).isEmpty) Text(S.t('no_data'), style: const TextStyle(color: C.sub)),
            for (final d in (t['deliveries'] as List)) ...[
              Padding(padding: const EdgeInsets.only(top: 6), child: Text('${d['delivery_note']}', style: const TextStyle(fontWeight: FontWeight.w700))),
              for (final p in (d['proofs'] as List))
                Text('${p['status']} • ${p['driver_name'] ?? p['driver']}${((p['cash_collected'] ?? 0) as num) > 0 ? ' • ${_fmt(p['cash_collected'])}' : ''}${(p['failure_reason'] ?? '') != '' ? ' • ${p['failure_reason']}' : ''}', style: const TextStyle(color: C.sub, fontSize: 13)),
            ],
          ],
        ]),
      ),
    );
  }
}

Map<String, dynamic> _demoReport(bool inv) => inv
    ? {'total_sold': 17000, 'total_collected': 4500, 'total_deductions': 1000, 'total_outstanding': 11500, 'note': null, 'rows': [
        {'invoice': 'SINV-0001', 'customer_name': 'Al-Nour Supermarket', 'sold': 10000, 'collected': 4500, 'deductions': 0, 'outstanding': 5500, 'status': 'Partly Paid', 'drivers': 'Ahmed', 'delivery_status': 'Delivered'},
        {'invoice': 'SINV-0002', 'customer_name': 'Al-Amal Store', 'sold': 5000, 'collected': 0, 'deductions': 1000, 'outstanding': 4000, 'status': 'Partly Paid', 'drivers': 'Mohamed', 'delivery_status': 'Delivered'},
        {'invoice': 'SINV-0003', 'customer_name': 'Al-Salam Grocery', 'sold': 2000, 'collected': 0, 'deductions': 0, 'outstanding': 2000, 'status': 'Unpaid', 'drivers': '', 'delivery_status': 'No proof yet'},
      ]}
    : {'total_sold': 17000, 'total_collected': 4500, 'total_deductions': 1000, 'total_outstanding': 11500, 'note': null, 'rows': [
        {'customer': 'C1', 'customer_name': 'Al-Nour Supermarket', 'sold': 10000, 'collected': 4500, 'deductions': 0, 'outstanding': 5500, 'status': 'Partly Paid', 'advances': 0},
        {'customer': 'C2', 'customer_name': 'Al-Amal Store', 'sold': 5000, 'collected': 0, 'deductions': 1000, 'outstanding': 4000, 'status': 'Partly Paid', 'advances': 700},
        {'customer': 'C3', 'customer_name': 'Al-Salam Grocery', 'sold': 2000, 'collected': 0, 'deductions': 0, 'outstanding': 2000, 'status': 'Unpaid', 'advances': 0},
      ]};

Map<String, dynamic> _demoTrace(String inv) => {
      'payments': inv == 'SINV-0001' ? [{'name': 'PE-0001', 'posting_date': '2026-11-20', 'allocated_amount': 4500}] : [],
      'credit_notes': inv == 'SINV-0002' ? [{'name': 'SINV-RET-0001', 'base_grand_total': -1000}] : [],
      'deliveries': [{'delivery_note': 'DN-0231', 'proofs': [{'status': 'Delivered', 'driver_name': 'Ahmed', 'cash_collected': 0}]}],
    };

Map<String, dynamic> _demoShift() => {
      'grand_total': 7300,
      'rows': [
        {'shift': 'SHIFT-00001', 'shift_status': 'Closed', 'driver_name': 'Ahmed', 'customer_name': 'Al-Nour Supermarket', 'deliveries': 1, 'cash': 4500, 'payment_entries': 'ACC-PAY-0001', 'entry_status': 'Draft'},
        {'shift': 'SHIFT-00002', 'shift_status': 'Closed', 'driver_name': 'Mohamed', 'customer_name': 'Al-Amal Store', 'deliveries': 1, 'cash': 2800, 'payment_entries': 'ACC-PAY-0002', 'entry_status': 'Submitted'},
      ],
    };

class _DashView extends StatefulWidget {
  const _DashView();
  @override
  State<_DashView> createState() => _DashViewState();
}

class _DashViewState extends State<_DashView> {
  int range = 0; // 0 month, 7 days, 1 today
  bool loading = true;
  String? error;
  Map<String, dynamic>? d;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      if (kDemo) {
        d = _demoDash();
      } else {
        final now = DateTime.now();
        final from = range == 0 ? DateTime(now.year, now.month, 1) : DateTime(now.year, now.month, now.day).subtract(Duration(days: range == 1 ? 0 : 6));
        d = await S.api.dashboard(_iso(from), _iso(now));
      }
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  List<double> _l(dynamic v) => [for (final x in (v as List<dynamic>)) (x as num).toDouble()];
  List<String> _s(dynamic v) => [for (final x in (v as List<dynamic>)) '$x'];

  Widget _card(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 10),
          child,
        ])),
      );

  Widget _kpi(String label, String value, Color col) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(color: C.sub, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: col))),
        ]),
      );

  @override
  Widget build(BuildContext c) {
    if (loading) return const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
    if (error != null) return Panel(child: Text('${S.t('load_err')}: $error', style: const TextStyle(color: C.red)));
    final k = d!['kpis'] as Map<String, dynamic>;
    final tr = d!['trend'] as Map<String, dynamic>;
    final dr = d!['by_driver'] as Map<String, dynamic>;
    final cu = d!['by_customer'] as Map<String, dynamic>;
    final ag = d!['aging'] as Map<String, dynamic>;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, children: [
        for (final r in const [[0, 'r_month'], [7, 'r_7'], [1, 'r_today']])
          ChoiceChip(label: Text(S.t('${r[1]}')), selected: range == r[0], onSelected: (_) { range = r[0] as int; load(); }),
      ]),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.55,
        children: [
          _kpi(S.t('sold'), _fmt(k['sold']), C.teal),
          _kpi(S.t('collected_pe'), _fmt(k['collected']), C.green),
          _kpi(S.t('outstanding'), _fmt(k['outstanding']), C.amber),
          _kpi(S.t('k_pct'), '${((k['collected_pct'] ?? 0) as num).toStringAsFixed(0)}%', C.green),
          _kpi(S.t('k_overdue'), _fmt(k['overdue']), C.red),
          _kpi(S.t('k_draft'), _fmt(k['draft_cash']), C.amber),
        ],
      ),
      const SizedBox(height: 12),
      _card(S.t('c_trend'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Legend([S.t('sold'), S.t('collected_pe')], const [C.teal, C.green]),
        const SizedBox(height: 8),
        BarsChart(labels: _s(tr['labels']), series: [_l(tr['sold']), _l(tr['collected'])], colors: const [C.teal, C.green]),
      ])),
      _card(S.t('c_driver'), (dr['labels'] as List).isEmpty ? Text(S.t('no_data')) : HBars(labels: _s(dr['labels']), values: _l(dr['cash']), color: C.green)),
      _card(S.t('c_customer'), (cu['labels'] as List).isEmpty ? Text(S.t('no_data')) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Legend([S.t('sold'), S.t('outstanding')], const [C.teal, C.amber]),
        const SizedBox(height: 6),
        HBars(labels: _s(cu['labels']), values: _l(cu['sold']), color: C.teal),
        const SizedBox(height: 6),
        HBars(labels: _s(cu['labels']), values: _l(cu['outstanding']), color: C.amber),
      ])),
      _card(S.t('c_aging'), BarsChart(labels: _s(ag['labels']), series: [_l(ag['outstanding'])], colors: const [C.red], height: 160)),
    ]);
  }
}

Map<String, dynamic> _demoDash() => {
      'kpis': {'sold': 480000, 'collected': 312000, 'outstanding': 168000, 'collected_pct': 65, 'overdue': 54000, 'draft_cash': 18500},
      'trend': {'labels': ['11-17', '11-18', '11-19', '11-20', '11-21', '11-22', '11-23'], 'sold': [52000, 61000, 48000, 70000, 66000, 58000, 74000], 'collected': [30000, 44000, 39000, 52000, 41000, 47000, 59000]},
      'by_driver': {'labels': ['Ahmed', 'Mohamed', 'Khaled', 'Youssef'], 'cash': [48200, 39100, 27400, 18500]},
      'by_customer': {'labels': ['Al-Nour', 'Al-Amal', 'Al-Salam', 'Al-Fajr'], 'sold': [120000, 95000, 70000, 41000], 'outstanding': [40000, 52000, 18000, 9000]},
      'aging': {'labels': ['Not due', '1-30', '31-60', '61-90', '90+'], 'outstanding': [88000, 42000, 21000, 11000, 6000]},
    };
