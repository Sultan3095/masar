import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'tracker.dart';

final api = Api();
late final Tracker tracker = Tracker(api);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await api.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        title: 'Masar',
        theme: ThemeData.dark(useMaterial3: true).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF14B8AD), brightness: Brightness.dark)),
        home: api.ready ? const Trips() : const Login(),
      );
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final s = TextEditingController(), k = TextEditingController(), sec = TextEditingController();
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('Masar')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            TextField(controller: s, decoration: const InputDecoration(labelText: 'Server (https://...)')),
            TextField(controller: k, decoration: const InputDecoration(labelText: 'API key')),
            TextField(controller: sec, obscureText: true, decoration: const InputDecoration(labelText: 'API secret')),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () async {
                  await api.save(s.text.trim().replaceAll(RegExp(r'/+$'), ''), k.text.trim(), sec.text.trim());
                  if (c.mounted) {
                    Navigator.pushReplacement(c, MaterialPageRoute(builder: (_) => const Trips()));
                  }
                },
                child: const Text('Sign in')),
          ]),
        ),
      );
}

class Trips extends StatefulWidget {
  const Trips({super.key});
  @override
  State<Trips> createState() => _TripsState();
}

class _TripsState extends State<Trips> {
  List<dynamic> trips = [];
  String msg = '';
  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final t = await api.myTrips();
      setState(() { trips = t; msg = t.isEmpty ? 'No trips today' : ''; });
    } catch (e) { setState(() => msg = 'Could not load trips: $e'); }
  }

  Future<void> toggle() async {
    if (tracker.running) {
      await tracker.stop();
    } else {
      final err = await tracker.start(trips.isNotEmpty ? trips.first['name'] as String : null);
      if (err != null) msg = err;
    }
    setState(() {});
  }

  Future<void> report(String dn, String status) async {
    String? reason;
    if (status == 'Failed') {
      reason = await showDialog<String>(context: context, builder: (c) {
        final t = TextEditingController();
        return AlertDialog(title: const Text('Failure reason'), content: TextField(controller: t),
            actions: [TextButton(onPressed: () => Navigator.pop(c, t.text), child: const Text('OK'))]);
      });
      if (reason == null || reason.isEmpty) return;
    }
    double? la, lo;
    try { final p = await Geolocator.getCurrentPosition(); la = p.latitude; lo = p.longitude; } catch (_) {}
    final ok = await api.reportStop(dn, status, lat: la, lng: lo, reason: reason);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Saved' : 'Failed, try again')));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text("Today's trip"), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: toggle,
            icon: Icon(tracker.running ? Icons.stop : Icons.play_arrow),
            label: Text(tracker.running ? 'End shift' : 'Start shift')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          if (msg.isNotEmpty) Text(msg),
          for (final t in trips) ...[
            Text(t['name'].toString(), style: Theme.of(c).textTheme.titleMedium),
            for (final s in (t['stops'] as List<dynamic>))
              Card(child: ListTile(
                title: Text('${s['idx']}. ${s['customer'] ?? ''}'),
                subtitle: Text('${s['address'] ?? ''}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'Nav' && s['lat'] != null) {
                      launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${s['lat']},${s['lng']}'),
                          mode: LaunchMode.externalApplication);
                    } else if (v != 'Nav' && s['delivery_note'] != null) {
                      report(s['delivery_note'] as String, v);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'Nav', child: Text('Navigate')),
                    PopupMenuItem(value: 'Arrived', child: Text('Arrived')),
                    PopupMenuItem(value: 'Delivered', child: Text('Delivered')),
                    PopupMenuItem(value: 'Failed', child: Text('Failed')),
                  ],
                ),
              )),
          ],
        ]),
      );
}
