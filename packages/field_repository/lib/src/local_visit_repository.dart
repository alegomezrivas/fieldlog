import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/sync_status.dart';
import 'package:field_repository/src/models/visit.dart';
import 'package:field_repository/src/outbox_writer.dart';
import 'package:field_repository/src/visit_repository.dart';

/// [VisitRepository] that writes to the local database.
final class LocalVisitRepository implements VisitRepository {
  /// The clock and the id generator are injected so tests can control them.
  /// In the app they are `DateTime.now` and a UUID v4 generator.
  new({required this._database, required this._clock, required this._newId});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;
  late final _outbox = OutboxWriter(_database, _newId);

  @override
  Stream<List<Visit>> watchVisits(String plotId) {
    final query = _database.customSelect(
      '''
      SELECT v.*, ${OutboxWriter.syncStatusSql(EntityType.visit, 'v')}
        AS sync_status
      FROM visits v
      WHERE v.plot_id = ? AND v.deleted_at IS NULL
      ORDER BY v.visited_at DESC, v.id
      ''',
      variables: [Variable.withString(plotId)],
      readsFrom: {_database.visits, _database.outbox},
    );

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          _toVisit(
            _database.visits.map(row.data),
            SyncStatus.values.byName(row.read<String>('sync_status')),
          ),
      ],
    );
  }

  @override
  Future<Visit> createVisit({
    required String plotId,
    required VisitType type,
    required double lat,
    required double lng,
    required DateTime visitedAt,
    String notes = '',
    double? accuracyM,
  }) async {
    _validate(lat: lat, lng: lng, accuracyM: accuracyM);

    return await _database.transaction(() async {
      final plot = await (_database.select(
        _database.plots,
      )..where((p) => p.id.equals(plotId))).getSingleOrNull();
      if (plot == null || plot.deletedAt != null) {
        throw StateError('Plot $plotId does not exist or was deleted');
      }

      final now = _clock().toUtc();
      final visit = Visit(
        id: _newId(),
        plotId: plotId,
        type: type,
        notes: notes.trim(),
        lat: lat,
        lng: lng,
        accuracyM: accuracyM,
        visitedAt: visitedAt.toUtc(),
        version: 0,
        updatedAt: now,
        syncStatus: SyncStatus.pending,
      );

      await _database
          .into(_database.visits)
          .insert(
            VisitsCompanion.insert(
              id: visit.id,
              plotId: visit.plotId,
              type: visit.type,
              notes: Value(visit.notes),
              lat: visit.lat,
              lng: visit.lng,
              accuracyM: Value(visit.accuracyM),
              visitedAt: visit.visitedAt,
              updatedAt: now,
            ),
          );
      await _outbox.queueCreate(
        type: EntityType.visit,
        entityId: visit.id,
        payload: visit.toPayload(),
        now: now,
      );
      return visit;
    });
  }

  @override
  Future<void> updateVisit(Visit visit) async {
    _validate(lat: visit.lat, lng: visit.lng, accuracyM: visit.accuracyM);

    await _database.transaction(() async {
      final row = await _findVisit(visit.id);
      if (row == null || row.deletedAt != null) {
        throw StateError('Visit ${visit.id} does not exist or was deleted');
      }

      final now = _clock().toUtc();
      final updated = Visit(
        id: row.id,
        plotId: row.plotId,
        type: visit.type,
        notes: visit.notes.trim(),
        lat: visit.lat,
        lng: visit.lng,
        accuracyM: visit.accuracyM,
        visitedAt: visit.visitedAt.toUtc(),
        version: row.version,
        updatedAt: now,
        syncStatus: SyncStatus.pending,
      );

      await _updateVisitRow(
        row.id,
        VisitsCompanion(
          type: Value(updated.type),
          notes: Value(updated.notes),
          lat: Value(updated.lat),
          lng: Value(updated.lng),
          accuracyM: Value(updated.accuracyM),
          visitedAt: Value(updated.visitedAt),
          updatedAt: Value(now),
        ),
      );
      await _outbox.queueUpdate(
        type: EntityType.visit,
        entityId: row.id,
        payload: updated.toPayload(),
        baseVersion: row.version,
        now: now,
      );
    });
  }

  @override
  Future<void> deleteVisit(String id) async {
    await _database.transaction(() async {
      final row = await _findVisit(id);
      if (row == null || row.deletedAt != null) return;

      final operations = await _outbox.operationsOf(EntityType.visit, id);
      if (operations.any((o) => o.state == OutboxState.conflict)) {
        throw StateError(
          'Visit $id has a conflict that must be resolved first',
        );
      }

      if (OutboxWriter.neverReachedServer(row.version, operations)) {
        await _outbox.removeVisit(id);
        return;
      }

      final now = _clock().toUtc();
      await _updateVisitRow(
        id,
        VisitsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await _outbox.queueDelete(
        type: EntityType.visit,
        entityId: id,
        baseVersion: row.version,
        now: now,
      );
    });
  }

  Future<VisitRow?> _findVisit(String id) => (_database.select(
    _database.visits,
  )..where((v) => v.id.equals(id))).getSingleOrNull();

  Future<void> _updateVisitRow(String id, VisitsCompanion changes) =>
      (_database.update(
        _database.visits,
      )..where((v) => v.id.equals(id))).write(changes);

  static void _validate({
    required double lat,
    required double lng,
    required double? accuracyM,
  }) {
    if (lat.isNaN || lat < -90 || lat > 90) {
      throw ArgumentError.value(lat, 'lat', 'must be between -90 and 90');
    }
    if (lng.isNaN || lng < -180 || lng > 180) {
      throw ArgumentError.value(lng, 'lng', 'must be between -180 and 180');
    }
    if (accuracyM != null && (accuracyM.isNaN || accuracyM < 0)) {
      throw ArgumentError.value(accuracyM, 'accuracyM', 'must be 0 or more');
    }
  }

  static Visit _toVisit(VisitRow row, SyncStatus status) => Visit(
    id: row.id,
    plotId: row.plotId,
    type: row.type,
    notes: row.notes,
    lat: row.lat,
    lng: row.lng,
    accuracyM: row.accuracyM,
    visitedAt: row.visitedAt,
    version: row.version,
    updatedAt: row.updatedAt,
    syncStatus: status,
  );
}
