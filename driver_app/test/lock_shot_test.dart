// Renders the fingerprint lock screen to real PNG files (Arabic and English) for the
// user guide. Runs in plain `flutter test` — no emulator — using the app's actual
// LockScreen widget, the bundled Amiri font and the SDK's Material icons font.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fleet_driver/bio.dart';
import 'package:fleet_driver/state.dart';
import 'package:fleet_driver/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('lock screen renders in Arabic and English', (tester) async {
    await tester.runAsync(() async {
      final amiri = FontLoader('Amiri')..addFont(rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
      await amiri.load();
      final root = Platform.environment['FLUTTER_ROOT'] ?? '';
      final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        final loader = FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then((b) => b.buffer.asByteData()));
        await loader.load();
      }
      Directory('lock_shots').createSync();
    });

    for (final lang in ['ar', 'en']) {
      S.lang = lang;
      final theme = buildTheme();
      final key = GlobalKey();
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Amiri')),
        home: Directionality(
          textDirection: lang == 'ar' ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: RepaintBoundary(key: key, child: LockScreen(onUnlock: () {})),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() async {
        final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: 2.0);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('lock_shots/lock_screen_$lang.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      expect(File('lock_shots/lock_screen_$lang.png').lengthSync(), greaterThan(20000));
    }
    addTearDown(tester.view.reset);
  });
}
