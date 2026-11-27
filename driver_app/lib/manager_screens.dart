import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'api.dart';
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
    final pages = [const _Overview(), const _LiveMap(), const _Drivers()];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Text(S.t('app'), style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(width: 10), if (kDemo) Chip2(S.t('sample'), C.amber)]),
        actions: [TextButton(onPressed: S.toggleLang, child: Text(S.t('lang'), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w700)))],
      ),
      body: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab])),
      bottomNavigationBar: NavigationBar(
        backgroundColor: C.surface,
        selectedIndex: tab,
        onDestinationSelected: (i) => S.mgrTab.value = i,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dashboard_rounded), label: S.t('overview')),
          NavigationDestination(icon: const Icon(Icons.map_rounded), label: S.t('live_map')),
          NavigationDestination(icon: const Icon(Icons.groups_rounded), label: S.t('drivers')),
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
          child: Panel(child: Row(children: [Icon(a['type'] == 'offline' ? Icons.signal_wifi_off_rounded : Icons.pause_circle_rounded, color: C.red), const SizedBox(width: 12), Expanded(child: Text('${a['driver']}: ${a['type']} ${a['minutes']} min'))])),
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

class _Drivers extends StatelessWidget {
  const _Drivers();
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(18), children: [
        for (final d in S.drivers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Row(children: [
                CircleAvatar(backgroundColor: dColor(d.state).withOpacity(0.2), child: Text(d.name.substring(0, 1), style: TextStyle(color: dColor(d.state), fontWeight: FontWeight.w800))),
                const SizedBox(width: 14),
                Expanded(child: Text(d.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                Chip2(S.t(d.state), dColor(d.state)),
              ]),
            ),
          ),
      ]);
}
