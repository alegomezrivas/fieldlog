import 'dart:math';

import 'package:field_repository/field_repository.dart' show GeoPoint;

/// WGS 84 equatorial radius, in metres.
const _earthRadiusM = 6378137.0;

/// Area enclosed by [ring], in hectares.
///
/// Uses a spherical Earth, which is off by well under 1% for plots of a farm.
/// The ring must not repeat its first point at the end.
double areaHa(List<GeoPoint> ring) {
  if (ring.length < 3) return 0;
  var sum = 0.0;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i];
    final b = ring[(i + 1) % ring.length];
    sum +=
        _radians(b.lng - a.lng) *
        (2 + sin(_radians(a.lat)) + sin(_radians(b.lat)));
  }
  return (sum * _earthRadiusM * _earthRadiusM / 2).abs() / 10000;
}

/// Whether [point] lies inside [ring], by ray casting. Points on the edge may
/// fall either way.
bool ringContains(List<GeoPoint> ring, GeoPoint point) {
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i];
    final b = ring[j];
    final crosses =
        (a.lat > point.lat) != (b.lat > point.lat) &&
        point.lng <
            (b.lng - a.lng) * (point.lat - a.lat) / (b.lat - a.lat) + a.lng;
    if (crosses) inside = !inside;
  }
  return inside;
}

/// The middle of the box around [points], to center a map on them.
GeoPoint centerOf(List<GeoPoint> points) {
  if (points.isEmpty) throw ArgumentError.value(points, 'points', 'is empty');
  final lngs = points.map((p) => p.lng);
  final lats = points.map((p) => p.lat);
  return GeoPoint(
    lng: (lngs.reduce(min) + lngs.reduce(max)) / 2,
    lat: (lats.reduce(min) + lats.reduce(max)) / 2,
  );
}

double _radians(double degrees) => degrees * pi / 180;
