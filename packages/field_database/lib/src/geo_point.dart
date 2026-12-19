import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

/// A position in WGS 84 degrees.
@immutable
final class GeoPoint {
  const new({required this.lng, required this.lat});

  final double lng;
  final double lat;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lng == lng && other.lat == lat;

  @override
  int get hashCode => Object.hash(lng, lat);

  @override
  String toString() => 'GeoPoint(lng: $lng, lat: $lat)';
}

/// Stores a plot outline as `[[lng, lat], ...]`, in GeoJSON coordinate order.
final class BoundaryConverter extends TypeConverter<List<GeoPoint>, String> {
  const new();

  @override
  List<GeoPoint> fromSql(String fromDb) {
    final points = (jsonDecode(fromDb) as List<Object?>).cast<List<Object?>>();
    return [
      for (final point in points)
        GeoPoint(
          lng: (point[0]! as num).toDouble(),
          lat: (point[1]! as num).toDouble(),
        ),
    ];
  }

  @override
  String toSql(List<GeoPoint> value) => jsonEncode([
    for (final point in value) [point.lng, point.lat],
  ]);
}
