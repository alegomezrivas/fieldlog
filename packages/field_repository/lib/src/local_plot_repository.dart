import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/plot.dart';
import 'package:field_repository/src/models/sync_status.dart';
import 'package:field_repository/src/outbox_writer.dart';
import 'package:field_repository/src/plot_repository.dart';

/// [PlotRepository] that writes to the local database.
///
/// The outbox rules live in [OutboxWriter]. The key one: an operation that may
/// have reached the server is never changed. A new operation is added instead.
final class LocalPlotRepository implements PlotRepository {
  /// The clock and the id generator are injected so tests can control them.
  /// In the app they are `DateTime.now` and a UUID v4 generator.
  new({required this._database, required this._clock, required this._newId});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;
  late final _outbox = OutboxWriter(_database, _newId);

  @override
  Stream<List<Plot>> watchPlots() {
    // The status is derived from the outbox in the same query, so the stream
    // also emits when only the outbox changes.
    final query = _database.customSelect(
      '''
      SELECT p.*, ${OutboxWriter.syncStatusSql(EntityType.plot, 'p')}
        AS sync_status
      FROM plots p
      WHERE p.deleted_at IS NULL
      ORDER BY p.name COLLATE NOCASE, p.id
      ''',
      readsFrom: {_database.plots, _database.outbox},
    );

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          _toPlot(
            _database.plots.map(row.data),
            SyncStatus.values.byName(row.read<String>('sync_status')),
          ),
      ],
    );
  }

  @override
  Future<Plot> createPlot({
    required String name,
    required String crop,
    required List<GeoPoint> boundary,
    required double areaHa,
  }) async {
    _validate(name: name, boundary: boundary, areaHa: areaHa);

    final now = _clock().toUtc();
    final plot = Plot(
      id: _newId(),
      name: name.trim(),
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
      await _outbox.queueCreate(
        type: EntityType.plot,
        entityId: plot.id,
        payload: plot.toPayload(),
        now: now,
      );
    });

    return plot;
  }

  @override
  Future<void> updatePlot(Plot plot) async {
    _validate(name: plot.name, boundary: plot.boundary, areaHa: plot.areaHa);

    await _database.transaction(() async {
      final row = await _findPlot(plot.id);
      if (row == null || row.deletedAt != null) {
        throw StateError('Plot ${plot.id} does not exist or was deleted');
      }

      final now = _clock().toUtc();
      final updated = Plot(
        id: row.id,
        name: plot.name.trim(),
        crop: plot.crop.trim(),
        boundary: plot.boundary,
        areaHa: plot.areaHa,
        version: row.version,
        updatedAt: now,
        syncStatus: SyncStatus.pending,
      );

      await _updatePlotRow(
        row.id,
        PlotsCompanion(
          name: Value(updated.name),
          crop: Value(updated.crop),
          boundary: Value(updated.boundary),
          areaHa: Value(updated.areaHa),
          updatedAt: Value(now),
        ),
      );
      await _outbox.queueUpdate(
        type: EntityType.plot,
        entityId: row.id,
        payload: updated.toPayload(),
        baseVersion: row.version,
        now: now,
      );
    });
  }

  @override
  Future<void> deletePlot(String id) async {
    await _database.transaction(() async {
      final row = await _findPlot(id);
      if (row == null || row.deletedAt != null) return;

      final operations = await _outbox.operationsOf(EntityType.plot, id);
      if (operations.any((o) => o.state == OutboxState.conflict)) {
        throw StateError('Plot $id has a conflict that must be resolved first');
      }

      final visits = await (_database.select(
        _database.visits,
      )..where((v) => v.plotId.equals(id))).get();

      if (OutboxWriter.neverReachedServer(row.version, operations)) {
        // The server has never seen this plot, so it cannot have its visits
        // either. Everything is removed as if it never existed.
        for (final visit in visits) {
          await _outbox.removeVisit(visit.id);
        }
        await _outbox.removeOperations(EntityType.plot, [id]);
        await (_database.delete(
          _database.plots,
        )..where((p) => p.id.equals(id))).go();
        return;
      }

      final now = _clock().toUtc();
      await _updatePlotRow(
        id,
        PlotsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await _deleteVisitsOfDeletedPlot(visits, now);
      await _outbox.queueDelete(
        type: EntityType.plot,
        entityId: id,
        baseVersion: row.version,
        now: now,
      );
    });
  }

  /// Visits the server never saw are removed. The server deletes the rest
  /// together with their plot, so they get no operation of their own.
  Future<void> _deleteVisitsOfDeletedPlot(
    List<VisitRow> visits,
    DateTime now,
  ) async {
    for (final visit in visits.where((v) => v.deletedAt == null)) {
      final operations = await _outbox.operationsOf(EntityType.visit, visit.id);
      if (OutboxWriter.neverReachedServer(visit.version, operations)) {
        await _outbox.removeVisit(visit.id);
      } else {
        await (_database.update(
          _database.visits,
        )..where((v) => v.id.equals(visit.id))).write(
          VisitsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
      }
    }
  }

  Future<PlotRow?> _findPlot(String id) => (_database.select(
    _database.plots,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<void> _updatePlotRow(String id, PlotsCompanion changes) =>
      (_database.update(
        _database.plots,
      )..where((p) => p.id.equals(id))).write(changes);

  static void _validate({
    required String name,
    required List<GeoPoint> boundary,
    required double areaHa,
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (boundary.length < 3) {
      throw ArgumentError.value(boundary, 'boundary', 'needs 3 points or more');
    }
    if (areaHa.isNaN || areaHa < 0) {
      throw ArgumentError.value(areaHa, 'areaHa', 'must be 0 or more');
    }
  }

  static Plot _toPlot(PlotRow row, SyncStatus status) => Plot(
    id: row.id,
    name: row.name,
    crop: row.crop,
    boundary: row.boundary,
    areaHa: row.areaHa,
    version: row.version,
    updatedAt: row.updatedAt,
    syncStatus: status,
  );
}
