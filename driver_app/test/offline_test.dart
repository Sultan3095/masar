import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';
import 'package:fleet_driver/state.dart';

class _OfflineHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _ThrowingClient();
}

class _ThrowingClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => throw const SocketException('offline');
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('offline queue: a stop report is saved on the phone first and survives a reload', () async {
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _OfflineHttpOverrides(); // every request throws: the phone is offline
    S.lang = 'en';
    S.queue = [];
    final stop = Stop(1, 'C', 'A', 'DN-1', const LatLng(30.0, 31.2), 0, '');
    // server is unreachable in the test (empty server address): the report must stay queued, not vanish
    await S.setStatus(stop, 'delivered', cash: 100);
    expect(stop.status, 'delivered');
    expect(S.queue.length, 1);
    expect(S.queue.first['dn'], 'DN-1');
    expect(S.queue.first['status'], 'Delivered');
    expect(S.queue.first['ref'], isNotEmpty);
    final p = await SharedPreferences.getInstance();
    final saved = (jsonDecode(p.getString('queue') ?? '[]') as List).cast<Map<String, dynamic>>();
    expect(saved.length, 1, reason: 'queue is persisted so nothing is lost if the app closes');
    // reload, like after an app restart
    S.queue = [];
    await S.loadLang();
    expect(S.queue.length, 1);
    expect(S.online, isFalse, reason: 'a failed flush marks the app offline');
  });

  test('trips cache: stops are rebuilt from the cached trips when the server is unreachable', () async {
    SharedPreferences.setMockInitialValues({
      'trips_cache': jsonEncode([
        {
          'name': 'DT-1',
          'stops': [
            {'idx': 1, 'customer': 'Al-Nour', 'address': 'Nasr City', 'delivery_note': 'DN-1', 'lat': 30.06, 'lng': 31.34},
            {'idx': 2, 'customer': 'Al-Amal', 'address': 'Heliopolis', 'delivery_note': 'DN-2', 'lat': 30.09, 'lng': 31.32},
          ],
        }
      ]),
    });
    S.online = true;
    S.tripsFromCache = false;
    await S.loadReal(); // no server configured: must fall back to the cache
    expect(S.online, isFalse);
    expect(S.tripsFromCache, isTrue);
    expect(S.stops.length, 2);
    expect(S.stops.first.customer, 'Al-Nour');
    expect(S.stops.first.dn, 'DN-1');
  });

  test('demo data: today team rows and routes match the server shape', () {
    HttpOverrides.global = null;
    S.lang = 'en';
    final team = demoTeamRows();
    expect(team.length, 5);
    for (final r in team) {
      for (final k in ['driver', 'driver_name', 'state', 'shift_status', 'planned', 'delivered', 'failed', 'cash']) {
        expect(r.containsKey(k), isTrue, reason: k);
      }
      expect(['moving', 'stopped', 'offline', 'no_signal'].contains(r['state']), isTrue);
      expect(['Open', 'Closed', 'None'].contains(r['shift_status']), isTrue);
    }
    final routes = demoRoutes();
    expect(routes.length, 2);
    for (final r in routes) {
      expect((r['points'] as List).length, greaterThan(10));
      expect(r['distance_km'], greaterThan(0));
      for (final v in (r['visits'] as List)) {
        expect(['Arrived', 'Delivered', 'Failed'].contains(v['status']), isTrue);
        expect(v['customer_name'], isNotNull);
        expect(v['latitude'], isNotNull);
      }
    }
    S.lang = 'ar';
    expect(demoTeamRows().first['driver_name'], 'أحمد');
    expect(demoRoutes().first['visits'].first['customer_name'], 'سوبر ماركت النور');
  });
}
