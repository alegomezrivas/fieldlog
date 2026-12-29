import 'dart:math';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A square of 1 km by 1 km near Faro, whose area is 100 ha.
  const lat = 37.05;
  const metresPerDegree = 6378137 * pi / 180;
  const dLat = 1000 / metresPerDegree;
  final dLng = dLat / cos(lat * pi / 180);
  final square = [
    const GeoPoint(lng: -7.9, lat: lat),
    GeoPoint(lng: -7.9 + dLng, lat: lat),
    GeoPoint(lng: -7.9 + dLng, lat: lat + dLat),
    const GeoPoint(lng: -7.9, lat: lat + dLat),
  ];

  group('areaHa', () {
    test('measures a known square to within 1%', () {
      expect(areaHa(square), closeTo(100, 1));
    });

    test('does not depend on the direction of the ring', () {
      expect(areaHa(square.reversed.toList()), closeTo(areaHa(square), 1e-9));
    });

    test('is 0 for fewer than 3 points', () {
      expect(areaHa(square.take(2).toList()), 0);
    });
  });

  group('ringContains', () {
    test('finds points inside and outside', () {
      final middle = GeoPoint(lng: -7.9 + dLng / 2, lat: lat + dLat / 2);
      const outside = GeoPoint(lng: -8, lat: lat);

      expect(ringContains(square, middle), isTrue);
      expect(ringContains(square, outside), isFalse);
    });
  });

  group('centerOf', () {
    test('is the middle of the bounding box', () {
      final center = centerOf(square);

      expect(center.lng, closeTo(-7.9 + dLng / 2, 1e-12));
      expect(center.lat, closeTo(lat + dLat / 2, 1e-12));
    });

    test('needs at least one point', () {
      expect(() => centerOf(const []), throwsArgumentError);
    });
  });
}
