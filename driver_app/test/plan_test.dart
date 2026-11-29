import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fleet_driver/state.dart';

void main() {
  test('orderStops: nearest-neighbor from the driver position', () {
    // A is farthest on paper first in the list; nearest-neighbor must visit B then C then A.
    final a = Stop(1, 'A', '', 'DN-1', const LatLng(30.10, 31.00), 0, '');
    final b = Stop(2, 'B', '', 'DN-2', const LatLng(30.01, 31.01), 0, '');
    final c = Stop(3, 'C', '', 'DN-3', const LatLng(30.05, 31.05), 0, '');
    final ordered = orderStops([a, b, c], const LatLng(30.00, 31.00));
    expect(ordered.map((s) => s.customer).toList(), ['B', 'C', 'A']);
  });

  test('orderStops: no start position keeps the original order', () {
    final a = Stop(1, 'A', '', 'DN-1', const LatLng(30.10, 31.00), 0, '');
    final b = Stop(2, 'B', '', 'DN-2', const LatLng(30.01, 31.01), 0, '');
    expect(orderStops([a, b], null).map((s) => s.customer).toList(), ['A', 'B']);
  });

  test('tripDay + stopsForDay: stops grouped by the trip departure day', () {
    final trips = [
      {
        'departure_time': '2026-11-29 08:00',
        'stops': [
          {'customer': 'X', 'address': 'addr', 'delivery_note': 'STP-1', 'lat': 30.0, 'lng': 31.0, 'estimated_arrival': ''},
        ],
      },
      {
        'departure_time': '2026-11-30 08:00',
        'stops': [
          {'customer': 'Y', 'address': 'addr', 'delivery_note': 'STP-2', 'lat': 30.1, 'lng': 31.1, 'estimated_arrival': ''},
        ],
      },
    ];
    expect(tripDay(trips[0]), '2026-11-29');
    expect(stopsForDay(trips, '2026-11-29').map((s) => s.customer).toList(), ['X']);
    expect(stopsForDay(trips, '2026-11-30').map((s) => s.customer).toList(), ['Y']);
    expect(stopsForDay(trips, '2026-12-01'), isEmpty);
  });
}
