import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/sync/local_records.dart';
import 'package:sync_engine/sync_engine.dart';

enum SyncIssueKind {
  /// The server holds another version. Resolved with `ConflictResolver`.
  conflict,

  /// The server refused the change. It can be retried, or discarded when it
  /// is a create or a delete.
  rejected,
}

/// A local change that needs the user before it can reach the server.
final class SyncIssue extends Equatable {
  const new({
    required this.opId,
    required this.kind,
    required this.record,
    required this.change,
    required this.local,
    this.remote,
    this.remoteVersion,
    this.error,
  });

  final String opId;
  final SyncIssueKind kind;
  final RecordKey record;

  /// What the local change does to the record.
  final ChangeKind change;

  /// The local data, or only the id for a delete.
  final Map<String, Object?> local;

  /// For a conflict: the server copy, or null if the server deleted it.
  final Map<String, Object?>? remote;
  final int? remoteVersion;

  /// For a rejection: what the server said.
  final String? error;

  /// An update cannot be discarded alone: the server copy it was based on is
  /// not stored here. The user edits the record instead, or retries.
  bool get canDiscard =>
      kind == SyncIssueKind.rejected && change != ChangeKind.update;

  @override
  List<Object?> get props => [
    opId,
    kind,
    record,
    change,
    local,
    remote,
    remoteVersion,
    error,
  ];
}

/// The changes that need the user, and what to do with rejected ones.
final class SyncIssues {
  new({required this._database, required this._newId});

  final FieldDatabase _database;
  final String Function() _newId;
  late final LocalRecords _records = LocalRecords(_database);

  /// Conflicts and rejections in the order the changes were made, again
  /// whenever they change.
  Stream<List<SyncIssue>> watch() {
    final query = _database.customSelect(
      '''
      SELECT o.op_id, o.entity_type, o.entity_id, o.kind, o.payload, o.state,
             o.last_error, c.remote_payload, c.remote_version
      FROM outbox o LEFT JOIN conflicts c ON c.op_id = o.op_id
      WHERE o.state IN ('${OutboxState.conflict.name}',
                        '${OutboxState.failed.name}')
      ORDER BY o.seq
      ''',
      readsFrom: {_database.outbox, _database.conflicts},
    );
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          if (row.read<String>('state') == OutboxState.failed.name ||
              row.read<String?>('remote_payload') != null)
            _toIssue(row),
      ],
    );
  }

  /// Sends a rejected change again, as a new operation.
  Future<void> retry(String opId) async {
    await _database.transaction(() async {
      await _rejected(opId);
      await (_database.update(
        _database.outbox,
      )..where((o) => o.opId.equals(opId))).write(
        OutboxCompanion(
          opId: Value(_newId()),
          state: const Value(OutboxState.pending),
          attempts: const Value(0),
          nextAttemptAt: const Value(null),
          lastError: const Value(null),
        ),
      );
    });
  }

  /// Drops a rejected create, with its record, or a rejected delete, which
  /// brings the record back.
  ///
  /// Throws a [StateError] for an update; see [SyncIssue.canDiscard].
  Future<void> discard(String opId) async {
    await _database.transaction(() async {
      final operation = await _rejected(opId);
      final key = RecordKey(operation.entityType.name, operation.entityId);
      switch (operation.kind) {
        case OperationKind.create:
          await _records.remove(key);
        case OperationKind.delete:
          await (_database.delete(
            _database.outbox,
          )..where((o) => o.opId.equals(opId))).go();
          await _records.undelete(key);
        case OperationKind.update:
          throw StateError('A rejected update cannot be discarded');
      }
    });
  }

  Future<OutboxEntry> _rejected(String opId) async {
    final operation = await (_database.select(
      _database.outbox,
    )..where((o) => o.opId.equals(opId))).getSingleOrNull();
    if (operation == null || operation.state != OutboxState.failed) {
      throw StateError('No rejected change with id $opId');
    }
    return operation;
  }

  static SyncIssue _toIssue(QueryRow row) {
    final remotePayload = row.read<String?>('remote_payload');
    final failed = row.read<String>('state') == OutboxState.failed.name;
    return SyncIssue(
      opId: row.read<String>('op_id'),
      kind: failed ? SyncIssueKind.rejected : SyncIssueKind.conflict,
      record: RecordKey(
        row.read<String>('entity_type'),
        row.read<String>('entity_id'),
      ),
      change: ChangeKind.values.byName(row.read<String>('kind')),
      local: jsonDecode(row.read<String>('payload')) as Map<String, Object?>,
      remote: remotePayload == null
          ? null
          : jsonDecode(remotePayload) as Map<String, Object?>?,
      remoteVersion: row.read<int?>('remote_version'),
      error: row.read<String?>('last_error'),
    );
  }
}
