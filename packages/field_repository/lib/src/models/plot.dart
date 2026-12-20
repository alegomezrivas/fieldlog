import 'package:equatable/equatable.dart';
import 'package:field_database/field_database.dart' show GeoPoint;
import 'package:field_repository/src/models/sync_status.dart';

/// A farm plot as the rest of the app sees it.
final class Plot extends Equatable {
  new({
    required this.id,
    required this.name,
    required this.crop,
    required List<GeoPoint> boundary,
    required this.areaHa,
    required this.version,
    required this.updatedAt,
    required this.syncStatus,
  }) : boundary = List.unmodifiable(boundary);

  final String id;
  final String name;
  final String crop;

  /// Outline of the plot, without repeating the first point at the end.
  final List<GeoPoint> boundary;
  final double areaHa;

  /// Last version confirmed by the server, or 0 if it was never synced.
  final int version;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  /// Body sent to the server for this plot.
  Map<String, Object?> toPayload() => {
    'id': id,
    'name': name,
    'crop': crop,
    'boundary': [
      for (final point in boundary) [point.lng, point.lat],
    ],
    'areaHa': areaHa,
    'updatedAt': updatedAt.toIso8601String(),
  };

  @override
  List<Object?> get props => [
    id,
    name,
    crop,
    boundary,
    areaHa,
    version,
    updatedAt,
    syncStatus,
  ];
}
