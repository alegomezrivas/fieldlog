import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/sync/local_records.dart';
import 'package:sync_engine/sync_engine.dart';

/// Reads a file of the photos folder by its name, or returns null if it is
/// not there.
typedef PhotoFileReader = Future<List<int>?> Function(String fileName);

/// [SyncStore] over the local database.
///
/// The image of a new photo is read with [PhotoFileReader] and uploaded
/// before the photo itself.
final class DriftSyncStore implements SyncStore {
  new({
    required this._database,
    required this._clock,
    this._readPhoto = _noPhotos,
  });

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final PhotoFileReader _readPhoto;
  late final LocalRecords _records = LocalRecords(_database);

  static Future<List<int>?> _noPhotos(String fileName) async => null;

  @override
  Future<void> recoverInterrupted() async {
    await (_database.update(_database.outbox)
          ..where((o) => o.state.equalsValue(OutboxState.sending)))
        .write(const OutboxCompanion(state: Value(OutboxState.pending)));
  }

  @override
  Future<List<PendingOperation>> operations() async {
    final rows = await (_database.select(
      _database.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();

    List<String> idsOf(EntityType type) => [
      for (final row in rows)
        if (row.entityType == type) row.entityId,
    ];
    final visitIds = idsOf(EntityType.visit);
    final photoIds = idsOf(EntityType.photo);
    final visits = visitIds.isEmpty
        ? const <VisitRow>[]
        : await (_database.select(
            _database.visits,
          )..where((v) => v.id.isIn(visitIds))).get();
    final photos = photoIds.isEmpty
        ? const <PhotoRow>[]
        : await (_database.select(
            _database.photos,
          )..where((p) => p.id.isIn(photoIds))).get();
    final parents = {
      for (final visit in visits) visit.id: RecordKey('plot', visit.plotId),
      for (final photo in photos) photo.id: RecordKey('visit', photo.visitId),
    };

    return [for (final row in rows) _toOperation(row, parents)];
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
  Future<List<int>?> attachmentOf(PendingOperation operation) async {
    if (operation.record.type != EntityType.photo.name ||
        operation.kind != ChangeKind.create ||
        operation.payload['remoteUrl'] != null) {
      return null;
    }
    final photo = await (_database.select(
      _database.photos,
    )..where((p) => p.id.equals(operation.record.id))).getSingleOrNull();
    final fileName = photo?.localPath;
    return fileName == null ? null : await _readPhoto(fileName);
  }

  @override
  Future<PendingOperation> markUploaded(
    PendingOperation operation,
    String url,
  ) {
    final uploaded = operation.withPayload({
      ...operation.payload,
      'remoteUrl': url,
    });
    return _database.transaction(() async {
      await (_database.update(_database.photos)
            ..where((p) => p.id.equals(operation.record.id)))
          .write(PhotosCompanion(remoteUrl: Value(url)));
      await _update(
        operation.opId,
        OutboxCompanion(payload: Value(jsonEncode(uploaded.payload))),
      );
      return uploaded;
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

  /// [parents] maps the id of a visit or a photo to the record it belongs
  /// to. Without an entry, the parent comes from the payload.
  static PendingOperation _toOperation(
    OutboxEntry row,
    Map<String, RecordKey> parents, {
    RecordKey? parent,
  }) {
    final payload = jsonDecode(row.payload) as Map<String, Object?>;
    RecordKey? fromPayload(String type, String field) {
      final id = payload[field];
      return id is String ? RecordKey(type, id) : null;
    }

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
      parent:
          parent ??
          parents[row.entityId] ??
          switch (row.entityType) {
            EntityType.visit => fromPayload('plot', 'plotId'),
            EntityType.photo => fromPayload('visit', 'visitId'),
            EntityType.plot => null,
          },
    );
  }
}
