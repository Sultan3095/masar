import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';
import 'bio.dart';
import 'manager_screens.dart';
import 'plan_screen.dart';
import 'receipt.dart';

Color stColor(String s) => {'pending': C.sub, 'arrived': C.amber, 'delivered': C.green, 'failed': C.red}[s]!;

/// The driver's current GPS fix, or null when permission or the sensor is unavailable.
/// Works offline (GPS is local to the phone).
Future<LatLng?> currentPos() async {
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
    final p = await Geolocator.getCurrentPosition();
    return LatLng(p.latitude, p.longitude);
  } catch (_) {
    return null;
  }
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final s = TextEditingController(), u = TextEditingController(), p = TextEditingController();
  @override
  void initState() {
    super.initState();
    S.addListener(_r);
    S.cmd.addListener(_cmd);
    if (S.api.server.isNotEmpty) { s.text = S.api.server; u.text = S.api.key; }
  }
  void _r() { if (mounted) setState(() {}); }
  void _cmd() async {
    if (S.cmd.value == 'fill_login') {
      for (final ch in 'demo.masar.app'.split('')) { s.text += ch; await Future.delayed(const Duration(milliseconds: 45)); }
      for (final ch in 'ahmed'.split('')) { u.text += ch; await Future.delayed(const Duration(milliseconds: 80)); }
      p.text = '••••••••';
    }
  }
  @override
  void dispose() { S.removeListener(_r); S.cmd.removeListener(_cmd); super.dispose(); }

  String err = '';
  bool busy = false;

  Future<void> go() async {
    if (kDemo) {
      S.role = 'driver';
      S.loadSample();
      if (mounted) Navigator.of(context).pushReplacement(softRoute(const DriverHome()));
      return;
    }
    setState(() { busy = true; err = ''; });
    await S.api.save(s.text.trim().replaceAll(RegExp(r'/+$'), ''), u.text.trim(), p.text.trim());
    try {
      S.applyWho(await S.api.whoami());
    } on AuthError {
      if (mounted) setState(() { busy = false; err = S.t('bad_login'); });
      return;
    } catch (e) {
      if (mounted) setState(() { busy = false; err = '${S.t('load_err')}: $e'; });
      return;
    }
    if (!S.isDriver && !S.isManager && !S.canReports) {
      if (mounted) setState(() { busy = false; err = S.t('no_access'); });
      return;
    }
    if (S.isDriver) {
      S.role = 'driver';
      await S.loadReal();
      S.startSync();
      if (mounted) Navigator.of(context).pushReplacement(softRoute(const DriverHome()));
    } else {
      S.role = 'manager';
      S.mgrTab.value = S.isManager ? 0 : 4; // an accountant lands on Reports
      if (S.isManager) S.loadManagerReal();
      if (mounted) Navigator.of(context).pushReplacement(softRoute(const ManagerHome()));
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(onPressed: S.toggleLang, child: Text(S.t('lang'), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w700)))),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutBack,
                builder: (_, v, ch) => Transform.scale(scale: v, child: Opacity(opacity: v.clamp(0, 1), child: ch)),
                child: Column(children: [
                  Container(
                    width: 92, height: 92,
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: [C.teal, C.tealDark]), borderRadius: BorderRadius.circular(28)),
                    child: const Icon(Icons.alt_route_rounded, size: 52, color: Colors.white),
                  ),
                  const SizedBox(height: 18),
                  Text(S.t('app'), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
                  Text(S.t('tagline'), style: const TextStyle(color: C.sub, fontSize: 15)),
                ]),
              ),
              const Spacer(),
              _field(s, S.t('server'), Icons.dns_rounded, false),
              const SizedBox(height: 12),
              _field(u, kDemo ? S.t('user') : S.t('api_key'), Icons.person_rounded, false),
              const SizedBox(height: 12),
              _field(p, kDemo ? S.t('pass') : S.t('api_secret'), Icons.lock_rounded, true),
              const SizedBox(height: 12),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err, style: const TextStyle(color: C.red))),
              BigButton(kDemo ? S.t('signin_driver') : S.t('signin'), Icons.local_shipping_rounded, C.teal, onTap: busy ? null : go),
              if (kDemo) const SizedBox(height: 12),
              if (kDemo) BigButton(S.t('signin_mgr'), Icons.dashboard_rounded, C.teal, outlined: true, onTap: () {
                S.role = 'manager';
                if (kDemo) { S.loadDrivers(); } else { S.loadManagerReal(); }
                Navigator.of(context).pushReplacement(softRoute(const ManagerHome()));
              }),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      );

  Widget _field(TextEditingController ctl, String label, IconData ic, bool obscure) => TextField(
        controller: ctl,
        obscureText: obscure,
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          prefixIcon: Icon(ic, color: C.sub),
          labelText: label,
          filled: true,
          fillColor: C.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      );
}

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});
  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  @override
  void initState() { super.initState(); S.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); super.dispose(); }

  Future<void> endShift() async {
    await S.toggleShift();
    if (!mounted) return;
    if (S.shiftError.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${S.t('load_err')}: ${S.shiftError}')));
      return;
    }
    await showModalBottomSheet(context: context, backgroundColor: C.surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))), builder: (_) => const ShiftSummary());
  }

  @override
  Widget build(BuildContext c) {
    final n = S.stops.length;
    final done = S.doneCount;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 40), children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(S.t('hello'), style: const TextStyle(color: C.sub, fontSize: 14)),
              Text(kDemo ? (S.lang == 'ar' ? 'أحمد' : 'Ahmed') : S.userName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            ])),
            TextButton(onPressed: S.toggleLang, child: Text(S.t('lang'), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w700))),
            if (!kDemo) IconButton(
              tooltip: S.t('bio_lock'),
              icon: Icon(S.bioLock ? Icons.lock_rounded : Icons.fingerprint_rounded, color: S.bioLock ? C.teal : C.sub),
              onPressed: () async {
                if (!S.bioLock && !await BioAuth.available()) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.t('bio_none'))));
                  return;
                }
                await S.setBioLock(!S.bioLock);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.t(S.bioLock ? 'bio_on' : 'bio_off'))));
              },
            ),
            if (!kDemo) IconButton(tooltip: S.t('signout'), icon: const Icon(Icons.logout_rounded, color: C.sub), onPressed: () async {
              await S.signOut();
              if (context.mounted) Navigator.of(context).pushReplacement(softRoute(const Login()));
            }),
          ]),
          if (!kDemo && (!S.online || S.queue.isNotEmpty)) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Panel(child: Row(children: [
              Icon(!S.online ? Icons.cloud_off_rounded : Icons.sync_rounded, color: C.amber),
              const SizedBox(width: 10),
              Expanded(child: Text(
                !S.online
                    ? '${S.t('offline_banner')}${S.queue.isNotEmpty ? ' (${S.queue.length})' : ''}'
                    : '${S.queue.length} ${S.t('waiting_sync')}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              )),
              TextButton(onPressed: () async { await S.flushQueue(); if (!kDemo) await S.loadReal(); }, child: Text(S.t('sync_now'))),
            ])),
          ),
          if (!kDemo && S.lastRefusal.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Panel(child: Row(children: [
              const Icon(Icons.error_rounded, color: C.red),
              const SizedBox(width: 10),
              Expanded(child: Text('${S.t('refused')}: ${S.lastRefusal}', style: const TextStyle(fontWeight: FontWeight.w700))),
              IconButton(icon: const Icon(Icons.close_rounded, color: C.sub), onPressed: S.dismissRefusal),
            ])),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Row(children: [
              Ring(n == 0 ? 0 : done / n, '$done/$n'),
              const SizedBox(width: 18),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.t('today'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Row(children: [
                  AnimatedContainer(duration: const Duration(milliseconds: 300), width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: S.shiftOn ? C.green : C.sub)),
                  const SizedBox(width: 6),
                  Text(S.shiftOn ? S.t('tracking_on') : S.t('tracking_off'), style: const TextStyle(color: C.sub, fontSize: 13)),
                ]),
              ])),
            ]),
          ),
          if (!kDemo && S.tripsFromCache)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(S.t('from_cache'), style: const TextStyle(color: C.sub, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          BigButton(S.shiftOn ? S.t('end_shift') : S.t('start_shift'), S.shiftOn ? Icons.stop_rounded : Icons.play_arrow_rounded,
              S.shiftOn ? C.red : C.teal, onTap: S.shiftOn ? endShift : S.toggleShift),
          const SizedBox(height: 10),
          BigButton(S.t('plan'), Icons.alt_route_rounded, C.teal, outlined: true,
              onTap: () => Navigator.of(context).push(softRoute(const PlanScreen()))),
          const SizedBox(height: 18),
          for (final s in S.stops) _StopCard(s),
        ]),
      ),
    );
  }
}

class _StopCard extends StatelessWidget {
  final Stop s;
  const _StopCard(this.s);
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Pressable(
          onTap: () => Navigator.of(c).push(softRoute(StopDetail(s))),
          child: Hero(
            tag: 'stop${s.idx}',
            child: Material(
              color: Colors.transparent,
              child: Panel(
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: 44, height: 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: stColor(s.status).withOpacity(0.18)),
                    child: Center(child: s.status == 'delivered'
                        ? const Icon(Icons.check_rounded, color: C.green)
                        : s.status == 'failed' ? const Icon(Icons.close_rounded, color: C.red)
                        : Text('${s.idx}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: stColor(s.status)))),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.customer, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(s.address, style: const TextStyle(color: C.sub, fontSize: 13)),
                  ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Chip2(S.t(s.status), stColor(s.status)),
                    const SizedBox(height: 6),
                    Text('${S.t('eta')} ${s.eta}', style: const TextStyle(color: C.sub, fontSize: 12)),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}

class StopDetail extends StatefulWidget {
  final Stop s;
  const StopDetail(this.s, {super.key});
  @override
  State<StopDetail> createState() => _StopDetailState();
}

class _StopDetailState extends State<StopDetail> {
  Stop get s => widget.s;
  @override
  void initState() { super.initState(); S.addListener(_r); S.cmd.addListener(_cmd); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); S.cmd.removeListener(_cmd); super.dispose(); }
  void _cmd() {
    switch (S.cmd.value) {
      case 'navigate': navigate(); break;
      case 'arrived': arrived(); break;
      case 'delivered': delivered(); break;
      case 'failed': failed(); break;
    }
  }

  void navigate() => Navigator.of(context).push(softRoute(RouteMap(s)));
  Future<void> arrived() async {
    final pos = kDemo ? null : await currentPos();
    await S.setStatus(s, 'arrived', lat: pos?.latitude, lng: pos?.longitude);
  }
  Future<void> delivered() async {
    final ok = await Navigator.of(context).push<bool>(softRoute(DeliverySheet(s)));
    if (ok == true && mounted) Navigator.of(context).pop();
  }
  Future<void> failed() async {
    final r = await showModalBottomSheet<String>(
        context: context, isScrollControlled: true, backgroundColor: C.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => const ReasonSheet());
    if (r != null) {
      final pos = kDemo ? null : await currentPos();
      await S.setStatus(s, 'failed', reason: r, lat: pos?.latitude, lng: pos?.longitude);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(leading: const BackButton(), title: Text(s.customer)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Hero(
                tag: 'stop${s.idx}',
                child: Material(
                  color: Colors.transparent,
                  child: Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(s.customer, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                        Chip2(S.t(s.status), stColor(s.status)),
                      ]),
                      const SizedBox(height: 6),
                      Row(children: [const Icon(Icons.place_rounded, size: 18, color: C.sub), const SizedBox(width: 6), Text(s.address, style: const TextStyle(color: C.sub))]),
                      const SizedBox(height: 14),
                      const Divider(color: C.line),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(s.dn, style: const TextStyle(color: C.sub)),
                        Text('${S.t('amount')}: ${s.amount.round()} ${S.t('egp')}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                    ]),
                  ),
                ),
              ),
              const Spacer(),
              BigButton(S.t('navigate'), Icons.navigation_rounded, C.teal, outlined: true, onTap: navigate),
              const SizedBox(height: 12),
              BigButton(S.t('btn_arrived'), Icons.flag_rounded, C.amber, onTap: s.status == 'pending' ? arrived : null),
              const SizedBox(height: 12),
              BigButton(S.t('btn_delivered'), Icons.check_circle_rounded, C.green, onTap: s.status == 'arrived' ? delivered : null),
              const SizedBox(height: 12),
              BigButton(S.t('btn_failed'), Icons.cancel_rounded, C.red, outlined: true, onTap: s.status == 'arrived' ? failed : null),
              if (s.status == 'delivered') ...[
                const SizedBox(height: 12),
                BigButton(S.t('print_receipt'), Icons.print_rounded, C.teal, outlined: true,
                    onTap: () => printReceipt(s, kDemo ? 'Ahmed' : S.userName)),
              ],
            ]),
          ),
        ),
      );
}

class DeliverySheet extends StatefulWidget {
  final Stop s;
  const DeliverySheet(this.s, {super.key});
  @override
  State<DeliverySheet> createState() => _DeliverySheetState();
}

class _DeliverySheetState extends State<DeliverySheet> {
  final sig = GlobalKey<SigPadState>();
  bool photo = false;
  List<int>? photoBytes;
  late final TextEditingController cash = TextEditingController(text: kDemo ? '' : widget.s.amount.round().toString());
  @override
  void initState() {
    super.initState();
    if (kDemo) _auto();
  }

  Future<void> _auto() async {
    await Future.delayed(const Duration(milliseconds: 4200));
    if (mounted) setState(() => photo = true);
    await Future.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => cash.text = widget.s.amount.round().toString());
    await Future.delayed(const Duration(milliseconds: 1800));
    if (mounted) confirm();
  }

  Future<void> takePhoto() async {
    if (kDemo) { setState(() => photo = true); return; }
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1280, imageQuality: 70);
      if (x == null) return;
      photoBytes = await x.readAsBytes();
      if (mounted) setState(() => photo = true);
    } catch (_) {}
  }

  Future<void> confirm() async {
    final sigBytes = kDemo ? null : await sig.currentState?.toPng();
    final pos = kDemo ? null : await currentPos();
    await S.setStatus(widget.s, 'delivered', cash: double.tryParse(cash.text) ?? 0,
        lat: pos?.latitude, lng: pos?.longitude, photo: photoBytes, signature: sigBytes);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: Text(S.t('btn_delivered'))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Text(S.t('signature'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SigPad(key: sig, auto: kDemo),
            Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: () => sig.currentState?.clear(), child: Text(S.t('clear')))),
            const SizedBox(height: 6),
            Text(S.t('photo'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            GestureDetector(onTap: takePhoto, child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              height: 110,
              decoration: BoxDecoration(
                  color: photo ? C.tealDark.withOpacity(0.35) : C.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: photo ? C.teal : C.line)),
              child: Center(child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: photo
                    ? Row(key: const ValueKey('ok'), mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_circle_rounded, color: C.teal), const SizedBox(width: 8), Text(S.t('photo_ok'))])
                    : const Icon(Icons.photo_camera_rounded, key: ValueKey('cam'), size: 36, color: C.sub),
              )),
            )),
            const SizedBox(height: 16),
            Text(S.t('cash'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: cash,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: InputDecoration(filled: true, fillColor: C.card, suffixText: S.t('egp'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
            ),
            const SizedBox(height: 22),
            BigButton(S.t('confirm'), Icons.check_circle_rounded, C.green, onTap: confirm),
          ]),
        ),
      );
}

class ReasonSheet extends StatefulWidget {
  const ReasonSheet({super.key});
  @override
  State<ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<ReasonSheet> {
  String? sel;
  @override
  void initState() {
    super.initState();
    if (kDemo) _auto();
  }
  Future<void> _auto() async {
    await Future.delayed(const Duration(milliseconds: 2200));
    if (mounted) setState(() => sel = 'r4');
    await Future.delayed(const Duration(milliseconds: 1800));
    if (mounted) Navigator.of(context).pop(S.t('r4'));
  }
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(S.t('reason'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          for (final k in ['r1', 'r2', 'r3', 'r4'])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Pressable(
                onTap: () => setState(() => sel = k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: sel == k ? C.red.withOpacity(0.18) : C.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sel == k ? C.red : C.line)),
                  child: Row(children: [Expanded(child: Text(S.t(k), style: const TextStyle(fontSize: 16))), if (sel == k) const Icon(Icons.check_rounded, color: C.red)]),
                ),
              ),
            ),
          const SizedBox(height: 6),
          BigButton(S.t('confirm_fail'), Icons.cancel_rounded, C.red, onTap: sel == null ? null : () => Navigator.of(c).pop(S.t(sel!)), fg: Colors.white),
        ]),
      );
}

class RouteMap extends StatelessWidget {
  final Stop s;
  const RouteMap(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    const start = LatLng(30.0444, 31.2357);
    final mid = LatLng((start.latitude + s.pos.latitude) / 2 + 0.01, (start.longitude + s.pos.longitude) / 2 - 0.01);
    final pts = [start, mid, s.pos];
    return Scaffold(
      appBar: AppBar(title: Text(S.t('route'))),
      body: Stack(children: [
        FlutterMap(
          options: MapOptions(initialCenter: mid, initialZoom: 11.5),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.fleettrack.fleet_driver'),
            PolylineLayer(polylines: [Polyline(points: pts, strokeWidth: 6, color: C.teal)]),
            MarkerLayer(markers: [
              Marker(point: start, width: 40, height: 40, child: const Icon(Icons.local_shipping_rounded, color: C.teal, size: 34)),
              Marker(point: s.pos, width: 44, height: 44, child: const Icon(Icons.location_on_rounded, color: C.red, size: 42)),
            ]),
          ],
        ),
        Positioned(
          left: 16, right: 16, bottom: 20,
          child: Panel(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.customer, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${S.t('eta')} ${s.eta}', style: const TextStyle(color: C.sub)),
              const SizedBox(height: 12),
              BigButton(S.t('open_maps'), Icons.open_in_new_rounded, C.teal, onTap: () => launchUrl(
                  Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${s.pos.latitude},${s.pos.longitude}'), mode: LaunchMode.externalApplication)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ShiftSummary extends StatelessWidget {
  const ShiftSummary({super.key});
  @override
  Widget build(BuildContext c) {
    Widget row(IconData i, String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [Icon(i, color: C.teal), const SizedBox(width: 12), Expanded(child: Text(k, style: const TextStyle(color: C.sub))), Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(S.t('summary'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        row(Icons.check_circle_rounded, S.t('delivered'), '${!kDemo && S.lastShift != null ? S.lastShift!['delivered'] : S.stops.where((x) => x.status == 'delivered').length}'),
        row(Icons.cancel_rounded, S.t('failed'), '${!kDemo && S.lastShift != null ? S.lastShift!['failed'] : S.stops.where((x) => x.status == 'failed').length}'),
        row(Icons.route_rounded, S.t('distance'), kDemo ? '68 ${S.t('km')}' : '-'),
        row(Icons.timer_rounded, S.t('duration'), kDemo ? '5:10' : '-'),
        row(Icons.payments_rounded, S.t('collected'), '${!kDemo && S.lastShift != null ? ((S.lastShift!['cash_total'] ?? 0) as num).round() : S.collected.round()} ${S.t('egp')}'),
      ]),
    );
  }
}
