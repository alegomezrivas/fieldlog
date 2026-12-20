import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/sync_status.dart';

/// Applies the outbox rules described in `docs/field_repository.md`.
///
/// Every method must run inside the caller's transaction, together with the
/// write to the record itself.
final class OutboxWriter {
  new(this._database, this._newId);

  final FieldDatabase _database;
  final String Function() _newId;

  /// True if the server may have applied [operation], even if its answer was
  /// lost. `attempts` grows before each request. Failed and conflicting
  /// operations were rejected by the server.
  static bool mayHaveReachedServer(OutboxEntry operation) =>
      operation.attempts > 0 &&
      operation.state != OutboxState.failed &&
      operation.state != OutboxState.conflict;

  /// True if the server cannot know a record: it never confirmed a version
  /// and none of its operations may have been applied.
  static bool neverReachedServer(int version, List<OutboxEntry> operations) =>
      version == 0 && !operations.any(mayHaveReachedServer);

  /// SQL expression with the [SyncStatus] name of the record behind [alias].
  static String syncStatusSql(EntityType type, String alias) {
    String hasOperationIn(List<OutboxState> states) {
      final names = states.map((state) => "'${state.name}'").join(', ');
      return '''
        EXISTS (SELECT 1 FROM outbox o
          WHERE o.entity_type = '${type.name}' AND o.entity_id = $alias.id
            AND o.state IN ($names))''';
    }

    return '''
      CASE
        WHEN ${hasOperationIn([OutboxState.conflict])}
          THEN '${SyncStatus.conflict.name}'
        WHEN ${hasOperationIn([OutboxState.failed])}
          THEN '${SyncStatus.failed.name}'
        WHEN ${hasOperationIn([OutboxState.pending, OutboxState.sending])}
          THEN '${SyncStatus.pending.name}'
        ELSE '${SyncStatus.synced.name}'
      END''';
  }

  /// Operations of one record, in sending order.
  Future<List<OutboxEntry>> operationsOf(EntityType type, String entityId) =>
      (_database.select(_database.outbox)
            ..where(
              (o) =>
                  o.entityType.equalsValue(type) & o.entityId.equals(entityId),
            )
            ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
          .get();

  Future<void> queueCreate({
    required EntityType type,
    required String entityId,
    required Map<String, Object?> payload,
    required DateTime now,
  }) => _add(
    type: type,
    entityId: entityId,
    kind: OperationKind.create,
    payload: payload,
    baseVersion: 0,
    now: now,
  );

  /// Queues the latest data of an existing record.
  Future<void> queueUpdate({
    required EntityType type,
    required String entityId,
    required Map<String, Object?> payload,
    required int baseVersion,
    required DateTime now,
  }) async {
    final last = (await operationsOf(type, entityId)).lastOrNull;

    if (last == null || mayHaveReachedServer(last)) {
      await _add(
        type: type,
        entityId: entityId,
        kind: OperationKind.update,
        payload: payload,
        baseVersion: baseVersion,
        now: now,
      );
    } else if (last.state == OutboxState.failed) {
      // The server rejected the old data, so the corrected data goes out as a
      // new operation. A new id keeps the server from ignoring it.
      await _rewrite(last, _retry(payload: payload));
    } else {
      // Never sent, or waiting for the user to resolve a conflict: the latest
      // data replaces the old one and the state stays as it is.
      await _rewrite(
        last,
        OutboxCompanion(payload: Value(jsonEncode(payload))),
      );
    }
  }

  /// Queues the deletion of a record the server may know.
  ///
  /// Callers remove records that never reached the server instead, and reject
  /// deletions while a conflict is unresolved.
  Future<void> queueDelete({
    required EntityType type,
    required String entityId,
    required int baseVersion,
    required DateTime now,
  }) async {
    final payload = {'id': entityId};
    final last = (await operationsOf(type, entityId)).lastOrNull;

    if (last == null || mayHaveReachedServer(last)) {
      await _add(
        type: type,
        entityId: entityId,
        kind: OperationKind.delete,
        payload: payload,
        baseVersion: baseVersion,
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
  }

  Future<void> removeOperations(EntityType type, List<String> ids) async {
    if (ids.isEmpty) return;
    await (_database.delete(_database.outbox)
          ..where((o) => o.entityType.equalsValue(type) & o.entityId.isIn(ids)))
        .go();
  }

  /// Removes a visit that the server never saw, with its photos and the
  /// operations of both.
  Future<void> removeVisit(String visitId) async {
    final photos = await (_database.select(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).get();

    await removeOperations(EntityType.photo, [
      for (final photo in photos) photo.id,
    ]);
    await removeOperations(EntityType.visit, [visitId]);
    await (_database.delete(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).go();
    await (_database.delete(
      _database.visits,
    )..where((v) => v.id.equals(visitId))).go();
  }

  Future<void> _add({
    required EntityType type,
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
          entityType: type,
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
}
