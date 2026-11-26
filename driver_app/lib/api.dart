import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

  bool get ready => server.isNotEmpty && key.isNotEmpty;
  Map<String, String> get _h => {
        'Authorization': 'token $key:$secret',
        'Content-Type': 'application/json',
      };
  Uri _u(String m) => Uri.parse('$server/api/method/fleet_track.fleet_track.api.$m');

  Future<List<dynamic>> myTrips() async {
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

  Future<bool> reportStop(String dn, String status,
      {double? lat, double? lng, String? reason, double cash = 0}) async {
    final r = await http
        .post(_u('report_stop'),
            headers: _h,
            body: jsonEncode({
              'delivery_note': dn, 'status': status, 'latitude': lat, 'longitude': lng,
              'failure_reason': reason, 'cash_collected': cash,
            }))
        .timeout(const Duration(seconds: 20));
    return r.statusCode == 200;
  }
}
