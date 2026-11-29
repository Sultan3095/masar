import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'api.dart';
import 'driver_screens.dart' show stColor;
import 'state.dart';
import 'theme.dart';

/// Visit plan: one day at a time, stops ordered nearest-first from the driver's position,
/// and the route drawn through them.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late String day;
  LatLng? here;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    day = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    if (!kDemo) _locate();
  }

  Future<void> _locate() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      final p = await Geolocator.getCurrentPosition();
      if (mounted) setState(() => here = LatLng(p.latitude, p.longitude));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext c) {
    final source = kDemo ? [ {'departure_time': '$day 08:00:00', 'stops': const []} ] : S.trips;
    final days = <String>{day, for (final tr in source) tripDay(tr)}.toList()..sort();
    final stops = kDemo ? S.stops : stopsForDay(S.trips, day);
    final ordered = orderStops(stops, here);
    final pts = [if (here != null) here!, for (final s in ordered) s.pos];
    final center = pts.isNotEmpty ? pts[pts.length ~/ 2] : const LatLng(30.05, 31.30);
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text(S.t('plan'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
          child: Wrap(spacing: 8, children: [
            for (final d in days)
              ChoiceChip(
                label: Text(d == _todayStr() ? S.t('rep_today') : d.substring(5)),
                selected: day == d,
                onSelected: (_) => setState(() => day = d),
              ),
          ]),
        ),
        SizedBox(
          height: MediaQuery.of(c).size.height * 0.42,
          child: FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: 11.5),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.fleettrack.fleet_driver'),
              if (pts.length >= 2) PolylineLayer(polylines: [Polyline(points: pts, strokeWidth: 5, color: C.teal)]),
              MarkerLayer(markers: [
                if (here != null)
                  Marker(point: here!, width: 34, height: 34, child: const Icon(Icons.my_location_rounded, color: C.teal, size: 28)),
                for (var i = 0; i < ordered.length; i++)
                  Marker(
                    point: ordered[i].pos, width: 34, height: 34,
                    child: CircleAvatar(
                      radius: 16, backgroundColor: stColor(ordered[i].status),
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ]),
            ]),
          ),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(18), children: [
            if (ordered.isEmpty) Center(child: Text(S.t('no_trips_day'), style: const TextStyle(color: C.sub))),
            for (var i = 0; i < ordered.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(child: Row(children: [
                  CircleAvatar(radius: 16, backgroundColor: stColor(ordered[i].status).withOpacity(0.2),
                      child: Text('${i + 1}', style: TextStyle(color: stColor(ordered[i].status), fontWeight: FontWeight.w800))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ordered[i].customer, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(ordered[i].address, style: const TextStyle(color: C.sub, fontSize: 13)),
                  ])),
                  Chip2(S.t(ordered[i].status), stColor(ordered[i].status)),
                ])),
              ),
          ]),
        ),
      ]),
    );
  }
}

String _todayStr() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}
