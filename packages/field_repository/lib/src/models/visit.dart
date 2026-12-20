import 'package:equatable/equatable.dart';
import 'package:field_database/field_database.dart' show VisitType;
import 'package:field_repository/src/models/sync_status.dart';

/// A visit to a plot as the rest of the app sees it.
final class Visit extends Equatable {
  const new({
    required this.id,
    required this.plotId,
    required this.type,
    required this.notes,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.visitedAt,
    required this.version,
    required this.updatedAt,
    required this.syncStatus,
  });

  final String id;
  final String plotId;
  final VisitType type;
  final String notes;
  final double lat;
  final double lng;

  /// GPS accuracy in metres, or null when the position was set by hand.
  final double? accuracyM;
  final DateTime visitedAt;

  /// Last version confirmed by the server, or 0 if it was never synced.
  final int version;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  /// Body sent to the server for this visit.
  Map<String, Object?> toPayload() => {
    'id': id,
    'plotId': plotId,
    'type': type.name,
    'notes': notes,
    'lat': lat,
    'lng': lng,
    'accuracyM': accuracyM,
    'visitedAt': visitedAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  @override
  List<Object?> get props => [
    id,
    plotId,
    type,
    notes,
    lat,
    lng,
    accuracyM,
    visitedAt,
    version,
    updatedAt,
    syncStatus,
  ];
}
