import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:battery_plus/battery_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

/// Collects GPS points while a shift is on, queues them locally (survives
/// offline and restarts) and uploads in batches. Foreground service on
/// Android, background location updates on iOS.
class Tracker {
  final Api api;
  Tracker(this.api);
  StreamSubscription<Position>? _sub;
  Timer? _flush;
  String? tripName;
  bool get running => _sub != null;

  Future<String?> start(String? trip) async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return 'Location permission denied';
    }
    tripName = trip;
    final LocationSettings s = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 25,
            intervalDuration: const Duration(seconds: 30),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Masar',
              notificationText: 'Tracking is on during your shift',
              enableWakeLock: true,
            ))
        : AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 25,
            activityType: ActivityType.automotiveNavigation,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
            allowBackgroundLocationUpdates: true);
    _sub = Geolocator.getPositionStream(locationSettings: s).listen(_onPos);
    _flush = Timer.periodic(const Duration(seconds: 60), (_) => flush());
    return null;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _flush?.cancel();
    _sub = null;
    await flush();
  }

  Future<void> _onPos(Position p) async {
    int? bat;
    try { bat = await Battery().batteryLevel; } catch (_) {}
    final pt = {
      'recorded_at': p.timestamp.toUtc().toIso8601String().replaceFirst('T', ' ').split('.').first,
      'latitude': p.latitude, 'longitude': p.longitude,
      'accuracy_m': p.accuracy, 'speed_mps': p.speed,
      'battery_pct': bat, 'is_mock': p.isMocked, 'delivery_trip': tripName,
    };
    final sp = await SharedPreferences.getInstance();
    final q = sp.getStringList('queue') ?? [];
    q.add(jsonEncode(pt));
    await sp.setStringList('queue', q);
  }

  Future<int> pending() async =>
      ((await SharedPreferences.getInstance()).getStringList('queue') ?? []).length;

  Future<void> flush() async {
    final sp = await SharedPreferences.getInstance();
    final q = sp.getStringList('queue') ?? [];
    if (q.isEmpty) return;
    final batch = q.take(200).map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    try {
      if (await api.pushLocations(batch)) {
        await sp.setStringList('queue', q.skip(batch.length).toList());
      }
    } catch (_) {/* offline: keep queue, retry next tick */}
  }
}
