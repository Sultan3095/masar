import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fleet_driver/bio.dart';
import 'package:fleet_driver/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/local_auth');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isDeviceSupported':
          return true;
        case 'canCheckBiometrics':
          return true;
        case 'getAvailableBiometrics':
          return ['fingerprint'];
        case 'authenticate':
          return true;
        default:
          return null;
      }
    });
  });

  test('BioAuth: phone with an enrolled fingerprint is available and authenticates', () async {
    expect(await BioAuth.available(), isTrue);
    expect(await BioAuth.authenticate('unlock'), isTrue);
  });

  test('fingerprint lock preference persists on the phone', () async {
    await S.setBioLock(true);
    expect(S.bioLock, isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool('bio_lock'), isTrue);
    await S.setBioLock(false);
    expect(p.getBool('bio_lock'), isFalse);
  });

  testWidgets('lock screen shows the prompt and the unlock button fires', (tester) async {
    S.lang = 'en';
    var tapped = false;
    await tester.pumpWidget(MaterialApp(home: LockScreen(onUnlock: () => tapped = true)));
    expect(find.text('Unlock with fingerprint or device PIN'), findsOneWidget);
    await tester.tap(find.text('Unlock'));
    expect(tapped, isTrue);
  });
}
