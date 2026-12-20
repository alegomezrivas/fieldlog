import 'dart:convert';

import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/plot.dart';
import 'package:field_repository/src/models/sync_status.dart';
import 'package:field_repository/src/plot_repository.dart';

/// [PlotRepository] that writes to the local database.
final class LocalPlotRepository implements PlotRepository {
  /// The clock and the id generator are injected so tests can control them.
  /// In the app they are `DateTime.now` and a UUID v4 generator.
  new({required this._database, required this._clock, required this._newId});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;

  @override
  Future<Plot> createPlot({
    required String name,
    required String crop,
    required List<GeoPoint> boundary,
    required double areaHa,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (boundary.length < 3) {
      throw ArgumentError.value(boundary, 'boundary', 'needs 3 points or more');
    }
    if (areaHa.isNaN || areaHa < 0) {
      throw ArgumentError.value(areaHa, 'areaHa', 'must be 0 or more');
    }

    final now = _clock().toUtc();
    final plot = Plot(
      id: _newId(),
      name: trimmedName,
      crop: crop.trim(),
      boundary: boundary,
      areaHa: areaHa,
      version: 0,
      updatedAt: now,
      syncStatus: SyncStatus.pending,
    );

    // Both writes succeed or neither does: a plot without its operation would
    // never reach the server, and an operation without its plot would send
    // data the user no longer sees.
    await _database.transaction(() async {
      await _database
          .into(_database.plots)
          .insert(
            PlotsCompanion.insert(
              id: plot.id,
              name: plot.name,
              crop: plot.crop,
              boundary: plot.boundary,
              areaHa: plot.areaHa,
              updatedAt: now,
            ),
          );
      await _database
          .into(_database.outbox)
          .insert(
            OutboxCompanion.insert(
              opId: _newId(),
              entityType: EntityType.plot,
              entityId: plot.id,
              kind: OperationKind.create,
              payload: jsonEncode(plot.toPayload()),
              baseVersion: plot.version,
              createdAt: now,
            ),
          );
    });

    return plot;
  }
}
