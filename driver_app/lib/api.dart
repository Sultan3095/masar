import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const bool kDemo = bool.fromEnvironment('DEMO');

class AuthError implements Exception {}

/// The server understood the report but refused it (for example: too far from the customer).
class RefusedError implements Exception {
  final String message;
  RefusedError(this.message);
  @override
  String toString() => message;
}

class Api {
  String server = '', key = '', secret = '';
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    server = p.getString('server') ?? '';
    key = p.getString('key') ?? '';
    secret = p.getString('secret') ?? '';
  }

  Future<void> save(String s, String k, String sec) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('server', s);
    await p.setString('key', k);
    await p.setString('secret', sec);
    server = s; key = k; secret = sec;
  }

  Future<void> signOut() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('key'); await p.remove('secret'); await p.remove('queue');
    key = ''; secret = '';
  }

  bool get ready => kDemo || (server.isNotEmpty && key.isNotEmpty);
  Map<String, String> get _h => {
        'Authorization': 'token $key:$secret',
        'Content-Type': 'application/json',
      };
  Uri _u(String m) => Uri.parse('$server/api/method/fleet_track.fleet_track.api.$m');

  Future<List<dynamic>> myTrips() async {
    if (kDemo) {
      return [
        {'name': 'DT-0042 (demo data)', 'stops': [
          {'idx': 1, 'customer': 'Al-Nour Supermarket', 'address': 'Nasr City, Cairo', 'delivery_note': 'DN-1', 'lat': 30.06, 'lng': 31.34},
          {'idx': 2, 'customer': 'Al-Amal Store', 'address': 'Heliopolis, Cairo', 'delivery_note': 'DN-2', 'lat': 30.09, 'lng': 31.32},
          {'idx': 3, 'customer': 'Al-Salam Grocery', 'address': 'Maadi, Cairo', 'delivery_note': 'DN-3', 'lat': 29.96, 'lng': 31.25},
          {'idx': 4, 'customer': 'Al-Fajr Market', 'address': 'Giza', 'delivery_note': 'DN-4', 'lat': 30.01, 'lng': 31.21},
        ]}
      ];
    }
    final r = await http.get(_u('my_trips'), headers: _h).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as List<dynamic>;
  }

  Future<bool> pushLocations(List<Map<String, dynamic>> pts) async {
    final r = await http
        .post(_u('push_locations'), headers: _h, body: jsonEncode({'points': jsonEncode(pts)}))
        .timeout(const Duration(seconds: 30));
    return r.statusCode == 200;
  }

  /// Sends one stop report. clientRef makes a retry safe: the server returns the first result instead of a second proof.
  /// Returns the Delivery Proof name. Throws on a network error or a server error (the caller then queues it).
  /// Returns null when the server refused it for good (for example a Delivery Note that is not on this driver's trip).
  Future<String?> reportStop(String dn, String status,
      {double? lat, double? lng, String? reason, double cash = 0, String? clientRef}) async {
    if (kDemo) return 'DEMO';
    final r = await http
        .post(_u('report_stop'),
            headers: _h,
            body: jsonEncode({
              'delivery_note': dn, 'status': status, 'latitude': lat, 'longitude': lng,
              'failure_reason': reason, 'cash_collected': cash, 'client_ref': clientRef,
            }))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode >= 500) throw Exception('HTTP ${r.statusCode}');
    if (r.statusCode != 200) {
      String msg = 'HTTP ${r.statusCode}';
      try {
        final b = jsonDecode(r.body);
        final sm = b['_server_messages'];
        if (sm != null) {
          final m = jsonDecode(sm[0]);
          msg = m['message'] ?? msg;
        }
      } catch (_) {}
      throw RefusedError(msg); // refused for good: the caller drops it from the queue and tells the driver
    }
    return (jsonDecode(r.body)['message']['proof'] as String?);
  }

  /// Who is signed in. Throws AuthError when the server or the key is wrong.
  Future<Map<String, dynamic>> whoami() async {
    final r = await http.get(_u('whoami'), headers: _h).timeout(const Duration(seconds: 20));
    if (r.statusCode == 401 || r.statusCode == 403 || r.statusCode == 404) throw AuthError();
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  Future<bool> attachProof(String proof, String kind, String filename, List<int> bytes) async {
    if (kDemo) return true;
    final r = await http
        .post(_u('attach_proof'),
            headers: _h,
            body: jsonEncode({'proof': proof, 'kind': kind, 'filename': filename, 'content_b64': base64Encode(bytes)}))
        .timeout(const Duration(seconds: 60));
    return r.statusCode == 200;
  }

  Future<dynamic> _get(String m) async {
    final r = await http.get(_u(m), headers: _h).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'];
  }

  Future<List<dynamic>> livePositions() async => (await _get('live_positions')) as List<dynamic>;
  Future<List<dynamic>> teamToday() async => (await _get('team_today')) as List<dynamic>;

  Future<List<dynamic>> routesVisits(String date) async {
    final u = _u('routes_visits').replace(queryParameters: {'date': date});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as List<dynamic>;
  }
  /// Receipt branding (company name + logo URL) from Masar Settings.
  Future<Map<String, dynamic>> receiptSettings() async {
    if (kDemo) return {'company': 'Al-Noor Trading', 'logo': ''};
    return (await _get('receipt_settings')) as Map<String, dynamic>;
  }

  /// Downloads a server file (the receipt logo) with the app's token, or null.
  Future<Uint8List?> fetchFile(String url) async {
    if (url.isEmpty || kDemo) return null;
    try {
      final r = await http.get(Uri.parse('$server$url'), headers: _h).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) return r.bodyBytes;
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>> kpis() async => (await _get('kpis')) as Map<String, dynamic>;
  Future<List<dynamic>> alerts() async => (await _get('alerts')) as List<dynamic>;

  Future<Map<String, dynamic>> salesVsCollected(String from, String to, String groupBy) async {
    final u = _u('sales_vs_collected').replace(queryParameters: {'from_date': from, 'to_date': to, 'group_by': groupBy});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> invoiceTrace(String invoice) async {
    final u = _u('invoice_trace').replace(queryParameters: {'invoice': invoice});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> shiftClose(String from, String to, String groupBy) async {
    final u = _u('shift_close').replace(queryParameters: {'from_date': from, 'to_date': to, 'group_by': groupBy});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  /// One of the Masar reports, run by ERPNext's own report runner (the server refuses anything not on its list).
  Future<Map<String, dynamic>> runReport(String report, Map<String, String> filters) async {
    final u = _u('report_rows').replace(queryParameters: {'report': report, 'filters': jsonEncode(filters)});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _post(String m) async {
    final r = await http.post(_u(m), headers: _h, body: '{}').timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> shiftOpen() => _post('shift_open');
  Future<Map<String, dynamic>> shiftEnd() => _post('shift_end');
  Future<Map<String, dynamic>> myShift() async => (await _get('my_shift')) as Map<String, dynamic>;

  Future<Map<String, dynamic>> dashboard(String from, String to) async {
    final u = _u('dashboard').replace(queryParameters: {'from_date': from, 'to_date': to});
    final r = await http.get(u, headers: _h).timeout(const Duration(seconds: 40));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return jsonDecode(r.body)['message'] as Map<String, dynamic>;
  }
}
