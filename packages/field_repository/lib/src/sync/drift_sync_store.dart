import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/sync/local_records.dart';
import 'package:sync_engine/sync_engine.dart';

/// [SyncStore] over the local database.
///
/// Photos are left out until they get their own sync in phase 4.
final class DriftSyncStore implements SyncStore {
  new({required this._database, required this._clock});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  late final LocalRecords _records = LocalRecords(_database);

  static final List<String> _handledTypes = [
    EntityType.plot.name,
    EntityType.visit.name,
  ];

  @override
  Future<void> recoverInterrupted() async {
    await (_database.update(_database.outbox)
          ..where((o) => o.state.equalsValue(OutboxState.sending)))
        .write(const OutboxCompanion(state: Value(OutboxState.pending)));
  }

  @override
  Future<List<PendingOperation>> operations() async {
    final rows =
        await (_database.select(_database.outbox)
              ..where((o) => o.entityType.isIn(_handledTypes))
              ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
            .get();

    final visitIds = [
      for (final row in rows)
        if (row.entityType == EntityType.visit) row.entityId,
    ];
    final visits = visitIds.isEmpty
        ? const <VisitRow>[]
        : await (_database.select(
            _database.visits,
          )..where((v) => v.id.isIn(visitIds))).get();
    final plotOfVisit = {for (final visit in visits) visit.id: visit.plotId};

    return [for (final row in rows) _toOperation(row, plotOfVisit)];
  }

  @override
  Future<PendingOperation?> markSending(PendingOperation operation) {
    return _database.transaction(() async {
      final row = await _find(operation.opId);
      if (row == null) return null;

      final changes = OutboxCompanion(
        state: const Value(OutboxState.sending),
        attempts: Value(row.attempts + 1),
      );
      await _update(operation.opId, changes);
      // Re-read inside the transaction: the repository may have replaced the
      // payload since the list of operations was read.
      final sending = (await _find(operation.opId))!;
      return _toOperation(sending, const {}, parent: operation.parent);
    });
  }

  @override
  Future<void> markAccepted(
    PendingOperation operation, {
    required int version,
  }) async {
    await _database.transaction(() async {
      await (_database.delete(
        _database.outbox,
      )..where((o) => o.opId.equals(operation.opId))).go();

      if (operation.kind == ChangeKind.delete) {
        await _records.remove(operation.record);
        await _records.settle(operation.record, confirmedVersion: version);
        return;
      }

      await _records.setVersion(operation.record, version);
      // The next changes of this record were made on the version just
      // confirmed, not on the one they were queued with.
      await (_database.update(_database.outbox)..where(
            (o) =>
                o.entityType.equals(operation.record.type) &
                o.entityId.equals(operation.record.id),
          ))
          .write(OutboxCompanion(baseVersion: Value(version)));
      await _records.settle(operation.record, confirmedVersion: version);
    });
  }

  @override
  Future<void> markRetry(
    PendingOperation operation, {
    required DateTime nextAttemptAt,
    required String error,
  }) => _update(
    operation.opId,
    OutboxCompanion(
      state: const Value(OutboxState.pending),
      nextAttemptAt: Value(nextAttemptAt.toUtc()),
      lastError: Value(error),
    ),
  );

  @override
  Future<void> markConflict(
    PendingOperation operation,
    RemoteRecord remote,
  ) async {
    await _database.transaction(() async {
      if (await _find(operation.opId) == null) return;
      await _update(
        operation.opId,
        const OutboxCompanion(
          state: Value(OutboxState.conflict),
          lastError: Value(null),
        ),
      );
      await _database
          .into(_database.conflicts)
          .insertOnConflictUpdate(
            ConflictsCompanion.insert(
              opId: operation.opId,
              entityId: operation.record.id,
              remotePayload: jsonEncode(remote.payload),
              remoteVersion: remote.version,
              detectedAt: _clock().toUtc(),
            ),
          );
    });
  }

  @override
  Future<void> markFailed(
    PendingOperation operation, {
    required String error,
  }) => _update(
    operation.opId,
    OutboxCompanion(
      state: const Value(OutboxState.failed),
      lastError: Value(error),
    ),
  );

  @override
  Future<String?> readCursor() async =>
      (await _database.select(_database.syncState).getSingleOrNull())?.cursor;

  @override
  Future<void> applyRemote(
    List<RemoteRecord> changes, {
    required String cursor,
  }) async {
    await _database.transaction(() async {
      for (final change in changes) {
        // Local changes go first; the server reports any conflict. The
        // change is kept so it is not lost once the cursor moves on.
        if (await _records.hasOperations(change.record)) {
          await _records.defer(change);
          continue;
        }

        final local = await _records.versionOf(change.record);
        if (local != null && local >= change.version) continue;
        if (local == null && change.isDeleted) continue;

        await _records.write(change);
      }

      await _database
          .into(_database.syncState)
          .insertOnConflictUpdate(
            SyncStateCompanion.insert(
              id: const Value(1),
              cursor: Value(cursor),
              lastSuccessAt: Value(_clock().toUtc()),
            ),
          );
    });
  }

  Future<OutboxEntry?> _find(String opId) => (_database.select(
    _database.outbox,
  )..where((o) => o.opId.equals(opId))).getSingleOrNull();

  Future<void> _update(String opId, OutboxCompanion changes) =>
      (_database.update(
        _database.outbox,
      )..where((o) => o.opId.equals(opId))).write(changes);

  static PendingOperation _toOperation(
    OutboxEntry row,
    Map<String, String> plotOfVisit, {
    RecordKey? parent,
  }) {
    final payload = jsonDecode(row.payload) as Map<String, Object?>;
    final plotId = row.entityType == EntityType.visit
        ? plotOfVisit[row.entityId] ?? payload['plotId'] as String?
        : null;

    return PendingOperation(
      seq: row.seq,
      opId: row.opId,
      record: RecordKey(row.entityType.name, row.entityId),
      kind: ChangeKind.values.byName(row.kind.name),
      payload: payload,
      baseVersion: row.baseVersion,
      attempts: row.attempts,
      state: OperationState.values.byName(row.state.name),
      nextAttemptAt: row.nextAttemptAt,
      parent: parent ?? (plotId == null ? null : RecordKey('plot', plotId)),
    );
  }
}
