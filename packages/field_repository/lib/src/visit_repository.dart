import 'package:field_database/field_database.dart' show VisitType;
import 'package:field_repository/src/models/visit.dart';

/// Reads and writes visits. The only entry point for visit changes.
abstract interface class VisitRepository {
  /// Visits of a plot that are not deleted, newest first, with their sync
  /// status.
  ///
  /// Emits again whenever a visit or its pending operations change.
  Stream<List<Visit>> watchVisits(String plotId);

  /// Stores a new visit and queues its creation for the server.
  ///
  /// Throws an [ArgumentError] if the data is not valid and a [StateError] if
  /// the plot does not exist or was deleted.
  Future<Visit> createVisit({
    required String plotId,
    required VisitType type,
    required double lat,
    required double lng,
    required DateTime visitedAt,
    String notes = '',
    double? accuracyM,
  });

  /// Saves the type, notes, position and date of [visit] and queues the
  /// change. A visit cannot move to another plot.
  ///
  /// Throws an [ArgumentError] if the data is not valid and a [StateError] if
  /// the visit does not exist or was deleted.
  Future<void> updateVisit(Visit visit);

  /// Deletes the visit and queues the deletion if needed.
  ///
  /// Throws a [StateError] while the visit has an unresolved conflict.
  /// Deleting a visit that does not exist or is already deleted does nothing.
  Future<void> deleteVisit(String id);
}
