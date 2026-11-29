import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fleet_driver/receipt.dart';
import 'package:fleet_driver/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('receipt PDF builds with the bundled Arabic font', () async {
    S.lang = 'ar';
    final stop = Stop(1, 'سوبر ماركت النور', 'شارع التحرير', 'DN-1024', const LatLng(30, 31), 0, '');
    stop.cashCollected = 1250;
    final bytes = await buildReceipt(stop, 'أحمد سامي');
    File('/tmp/receipt_test.pdf').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(1000));
  });

  test('receipt PDF renders the company name and logo from settings', () async {
    S.lang = 'en';
    // 1x1 white PNG
    final logo = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final stop = Stop(1, 'Al-Nour Supermarket', 'Nasr City', 'DN-1024', const LatLng(30, 31), 0, '');
    stop.cashCollected = 1250;
    final bytes = await buildReceipt(stop, 'Ahmed Samy', company: 'Masar Test Co', logo: logo);
    File('/tmp/receipt_logo_test.pdf').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(1000));
  });
}
