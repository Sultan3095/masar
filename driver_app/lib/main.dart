import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api.dart';
import 'bio.dart';
import 'director.dart';
import 'driver_screens.dart';
import 'state.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await S.api.load();
  await S.loadLang();
  await S.loadBio();
  runApp(const App());
  if (kDemo) { if (kScene == 'reports') { runReportsScene(); } else { runDemo(); } }
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  bool _unlocked = false, _checking = false;

  @override
  void initState() { super.initState(); S.addListener(_r); }
  void _r() { if (mounted) setState(() {}); }
  @override
  void dispose() { S.removeListener(_r); super.dispose(); }

  Future<void> _tryUnlock() async {
    if (_checking || _unlocked) return;
    _checking = true;
    final ok = await BioAuth.authenticate(S.t('bio_unlock'));
    if (mounted) setState(() { _unlocked = ok; _checking = false; });
  }

  @override
  Widget build(BuildContext c) => MaterialApp(
        navigatorKey: navKey,
        title: 'Masar',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: Locale(S.lang),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: Builder(builder: (ctx) {
          final locked = S.bioLock && !kDemo && !_unlocked;
          if (locked && !_checking) WidgetsBinding.instance.addPostFrameCallback((_) => _tryUnlock());
          return locked ? LockScreen(onUnlock: _tryUnlock) : const Login();
        }),
        builder: (ctx, child) => Stack(children: [
          child!,
          if (kDemo)
            Positioned(
              left: 0, right: 0, bottom: 0,
              child: SafeArea(
                child: ValueListenableBuilder<String>(
                  valueListenable: S.caption,
                  builder: (_, v, __) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: v.isEmpty
                        ? const SizedBox.shrink(key: ValueKey('none'))
                        : Container(
                            key: ValueKey(v),
                            margin: const EdgeInsets.fromLTRB(24, 0, 24, 78),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(color: const Color(0xE6000000), borderRadius: BorderRadius.circular(14)),
                            child: Directionality(
                              textDirection: S.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                              child: DefaultTextStyle(
                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                                textAlign: TextAlign.center,
                                child: Text(v),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
        ]),
      );
}
