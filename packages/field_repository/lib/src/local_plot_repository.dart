import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/plot.dart';
import 'package:field_repository/src/models/sync_status.dart';
import 'package:field_repository/src/plot_repository.dart';

/// [PlotRepository] that writes to the local database.
///
/// The rules for the outbox are described in `docs/field_repository.md`. The
/// key one: an operation that may have reached the server is never changed.
/// A new operation is added instead.
final class LocalPlotRepository implements PlotRepository {
  /// The clock and the id generator are injected so tests can control them.
  /// In the app they are `DateTime.now` and a UUID v4 generator.
  new({required this._database, required this._clock, required this._newId});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;

  @override
  Stream<List<Plot>> watchPlots() {
    // The status is derived from the outbox in the same query, so the stream
    // also emits when only the outbox changes.
    final entity = EntityType.plot.name;
    String hasOperationIn(List<OutboxState> states) {
      final names = states.map((state) => "'${state.name}'").join(', ');
      return '''
        EXISTS (SELECT 1 FROM outbox o
          WHERE o.entity_type = '$entity' AND o.entity_id = p.id
            AND o.state IN ($names))''';
    }

    final query = _database.customSelect(
      '''
      SELECT p.*,
        CASE
          WHEN ${hasOperationIn([OutboxState.conflict])}
            THEN '${SyncStatus.conflict.name}'
          WHEN ${hasOperationIn([OutboxState.failed])}
            THEN '${SyncStatus.failed.name}'
          WHEN ${hasOperationIn([OutboxState.pending, OutboxState.sending])}
            THEN '${SyncStatus.pending.name}'
          ELSE '${SyncStatus.synced.name}'
        END AS sync_status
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
      await _addOperation(
        entityId: plot.id,
        kind: OperationKind.create,
        payload: plot.toPayload(),
        baseVersion: plot.version,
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

      final payload = updated.toPayload();
      final last = (await _operationsOf(EntityType.plot, row.id)).lastOrNull;

      if (last == null || _mayHaveReachedServer(last)) {
        await _addOperation(
          entityId: row.id,
          kind: OperationKind.update,
          payload: payload,
          baseVersion: row.version,
          now: now,
        );
      } else if (last.state == OutboxState.failed) {
        // The server rejected the old data, so the corrected data goes out as
        // a new operation. A new id keeps the server from ignoring it.
        await _rewrite(last, _retry(payload: payload));
      } else {
        // Never sent, or waiting for the user to resolve a conflict: the
        // latest data replaces the old one and the state stays as it is.
        await _rewrite(
          last,
          OutboxCompanion(payload: Value(jsonEncode(payload))),
        );
      }
    });
  }

  @override
  Future<void> deletePlot(String id) async {
    await _database.transaction(() async {
      final row = await _findPlot(id);
      if (row == null || row.deletedAt != null) return;

      final operations = await _operationsOf(EntityType.plot, id);
      if (operations.any((o) => o.state == OutboxState.conflict)) {
        throw StateError('Plot $id has a conflict that must be resolved first');
      }

      final visits = await (_database.select(
        _database.visits,
      )..where((v) => v.plotId.equals(id))).get();

      if (_neverReachedServer(row.version, operations)) {
        // The server has never seen this plot, so it cannot have its visits
        // either. Everything is removed as if it never existed.
        for (final visit in visits) {
          await _removeVisit(visit.id);
        }
        await _removeOperations(EntityType.plot, [id]);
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

      final payload = {'id': id};
      final last = operations.lastOrNull;

      if (last == null || _mayHaveReachedServer(last)) {
        await _addOperation(
          entityId: id,
          kind: OperationKind.delete,
          payload: payload,
          baseVersion: row.version,
          now: now,
        );
      } else if (last.state == OutboxState.failed) {
        await _rewrite(
          last,
          _retry(payload: payload, kind: OperationKind.delete),
        );
      } else {
        // An update that was never sent becomes the deletion.
        await _rewrite(
          last,
          OutboxCompanion(
            kind: const Value(OperationKind.delete),
            payload: Value(jsonEncode(payload)),
          ),
        );
      }
    });
  }

  /// Visits the server never saw are removed. The server deletes the rest
  /// together with their plot, so they get no operation of their own.
  Future<void> _deleteVisitsOfDeletedPlot(
    List<VisitRow> visits,
    DateTime now,
  ) async {
    for (final visit in visits.where((v) => v.deletedAt == null)) {
      final operations = await _operationsOf(EntityType.visit, visit.id);
      if (_neverReachedServer(visit.version, operations)) {
        await _removeVisit(visit.id);
      } else {
        await (_database.update(
          _database.visits,
        )..where((v) => v.id.equals(visit.id))).write(
          VisitsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
      }
    }
  }

  /// True if the server may have applied [operation], even if its answer was
  /// lost. `attempts` grows before each request. Failed and conflicting
  /// operations were rejected by the server.
  static bool _mayHaveReachedServer(OutboxEntry operation) =>
      operation.attempts > 0 &&
      operation.state != OutboxState.failed &&
      operation.state != OutboxState.conflict;

  /// True if the server cannot know a record: it never confirmed a version
  /// and none of its operations may have been applied.
  static bool _neverReachedServer(int version, List<OutboxEntry> operations) =>
      version == 0 && !operations.any(_mayHaveReachedServer);

  /// Changes that send a rejected operation again as a new one.
  OutboxCompanion _retry({
    required Map<String, Object?> payload,
    OperationKind? kind,
  }) => OutboxCompanion(
    opId: Value(_newId()),
    kind: kind == null ? const Value.absent() : Value(kind),
    payload: Value(jsonEncode(payload)),
    state: const Value(OutboxState.pending),
    attempts: const Value(0),
    nextAttemptAt: const Value(null),
    lastError: const Value(null),
  );

  Future<PlotRow?> _findPlot(String id) => (_database.select(
    _database.plots,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<void> _updatePlotRow(String id, PlotsCompanion changes) =>
      (_database.update(
        _database.plots,
      )..where((p) => p.id.equals(id))).write(changes);

  Future<List<OutboxEntry>> _operationsOf(EntityType type, String entityId) =>
      (_database.select(_database.outbox)
            ..where(
              (o) =>
                  o.entityType.equalsValue(type) & o.entityId.equals(entityId),
            )
            ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
          .get();

  Future<void> _addOperation({
    required String entityId,
    required OperationKind kind,
    required Map<String, Object?> payload,
    required int baseVersion,
    required DateTime now,
  }) => _database
      .into(_database.outbox)
      .insert(
        OutboxCompanion.insert(
          opId: _newId(),
          entityType: EntityType.plot,
          entityId: entityId,
          kind: kind,
          payload: jsonEncode(payload),
          baseVersion: baseVersion,
          createdAt: now,
        ),
      );

  Future<void> _rewrite(OutboxEntry operation, OutboxCompanion changes) =>
      (_database.update(
        _database.outbox,
      )..where((o) => o.seq.equals(operation.seq))).write(changes);

  Future<void> _removeOperations(EntityType type, List<String> ids) async {
    if (ids.isEmpty) return;
    await (_database.delete(_database.outbox)
          ..where((o) => o.entityType.equalsValue(type) & o.entityId.isIn(ids)))
        .go();
  }

  /// Removes a visit that the server never saw, with its photos and the
  /// operations of both.
  Future<void> _removeVisit(String visitId) async {
    final photos = await (_database.select(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).get();

    await _removeOperations(EntityType.photo, [
      for (final photo in photos) photo.id,
    ]);
    await _removeOperations(EntityType.visit, [visitId]);
    await (_database.delete(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).go();
    await (_database.delete(
      _database.visits,
    )..where((v) => v.id.equals(visitId))).go();
  }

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
