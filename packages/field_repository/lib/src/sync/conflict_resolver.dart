import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/sync/local_records.dart';
import 'package:sync_engine/sync_engine.dart';

/// Resolves the conflicts the server reported.
final class ConflictResolver {
  new({required this._database, required this._newId});

  final FieldDatabase _database;
  final String Function() _newId;
  late final LocalRecords _records = LocalRecords(_database);

  /// Operation ids waiting for the user to choose, oldest first.
  Future<List<String>> pending() async {
    final rows = await (_database.select(
      _database.conflicts,
    )..orderBy([(c) => OrderingTerm.asc(c.detectedAt)])).get();
    return [for (final row in rows) row.opId];
  }

  /// Keeps the local data and sends it again on top of the server version.
  Future<void> keepMine(String opId) async {
    await _database.transaction(() async {
      final (:conflict, :operation) = await _load(opId);
      final key = RecordKey(operation.entityType.name, operation.entityId);
      final remoteDeleted = jsonDecode(conflict.remotePayload) == null;

      if (remoteDeleted && operation.kind == OperationKind.delete) {
        // Both sides want the record gone.
        await _records.remove(key);
        await _records.settle(key);
        return;
      }

      // The conflict row points to the operation, so it goes first.
      await _deleteConflict(opId);
      await _records.setVersion(key, conflict.remoteVersion);
      await (_database.update(
        _database.outbox,
      )..where((o) => o.opId.equals(opId))).write(
        OutboxCompanion(
          // The server remembers the answer to the old id.
          opId: Value(_newId()),
          // A record the server deleted can only come back as a new one.
          kind: remoteDeleted
              ? const Value(OperationKind.create)
              : const Value.absent(),
          state: const Value(OutboxState.pending),
          attempts: const Value(0),
          nextAttemptAt: const Value(null),
          lastError: const Value(null),
        ),
      );
      await (_database.update(_database.outbox)..where(
            (o) =>
                o.entityType.equalsValue(operation.entityType) &
                o.entityId.equals(operation.entityId),
          ))
          .write(OutboxCompanion(baseVersion: Value(conflict.remoteVersion)));
    });
  }

  /// Drops the local changes of the record and keeps the server copy.
  Future<void> keepTheirs(String opId) async {
    await _database.transaction(() async {
      final (:conflict, :operation) = await _load(opId);
      final key = RecordKey(operation.entityType.name, operation.entityId);

      await _records.removeOperations(operation.entityType, [
        operation.entityId,
      ]);
      await _records.write(
        RemoteRecord(
          record: key,
          version: conflict.remoteVersion,
          payload: jsonDecode(conflict.remotePayload) as Map<String, Object?>?,
        ),
      );
      // The server may have changed the record again since the conflict.
      await _records.settle(key);
    });
  }

  Future<({ConflictRow conflict, OutboxEntry operation})> _load(
    String opId,
  ) async {
    final conflict = await (_database.select(
      _database.conflicts,
    )..where((c) => c.opId.equals(opId))).getSingleOrNull();
    if (conflict == null) throw StateError('No conflict for operation $opId');

    final operation = await (_database.select(
      _database.outbox,
    )..where((o) => o.opId.equals(opId))).getSingle();
    return (conflict: conflict, operation: operation);
  }

  Future<void> _deleteConflict(String opId) => (_database.delete(
    _database.conflicts,
  )..where((c) => c.opId.equals(opId))).go();
}
