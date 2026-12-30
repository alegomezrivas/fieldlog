import 'package:sync_engine/sync_engine.dart';

/// [SyncStore] kept in memory, with the same contract as the database one.
final class InMemorySyncStore implements SyncStore {
  final List<PendingOperation> outbox = [];
  final Map<RecordKey, int> versions = {};
  final Map<RecordKey, Map<String, Object?>> records = {};
  final Map<String, RemoteRecord> conflicts = {};
  final Map<String, String> errors = {};

  /// Files waiting to be uploaded, by record. Uploading removes them.
  final Map<RecordKey, List<int>> attachments = {};
  String? cursor;
  int _seq = 0;

  /// Queues a local change, as the repository would.
  PendingOperation queue(
    RecordKey record,
    ChangeKind kind, {
    Map<String, Object?> payload = const {},
    RecordKey? parent,
  }) {
    final operation = PendingOperation(
      seq: ++_seq,
      opId: 'op-$_seq',
      record: record,
      kind: kind,
      payload: payload,
      baseVersion: versions[record] ?? 0,
      attempts: 0,
      state: OperationState.pending,
      parent: parent,
    );
    outbox.add(operation);
    return operation;
  }

  PendingOperation? find(String opId) =>
      outbox.where((o) => o.opId == opId).firstOrNull;

  void replace(
    PendingOperation operation, {
    OperationState? state,
    int? attempts,
    int? baseVersion,
    DateTime? nextAttemptAt,
  }) {
    final index = outbox.indexWhere((o) => o.opId == operation.opId);
    outbox[index] = PendingOperation(
      seq: operation.seq,
      opId: operation.opId,
      record: operation.record,
      kind: operation.kind,
      payload: operation.payload,
      baseVersion: baseVersion ?? operation.baseVersion,
      attempts: attempts ?? operation.attempts,
      state: state ?? operation.state,
      nextAttemptAt: nextAttemptAt ?? operation.nextAttemptAt,
      parent: operation.parent,
    );
  }

  @override
  Future<void> recoverInterrupted() async {
    for (final operation in outbox.toList()) {
      if (operation.state == OperationState.sending) {
        replace(operation, state: OperationState.pending);
      }
    }
  }

  @override
  Future<List<PendingOperation>> operations() async => List.of(outbox);

  @override
  Future<List<int>?> attachmentOf(PendingOperation operation) async =>
      attachments[operation.record];

  @override
  Future<PendingOperation> markUploaded(
    PendingOperation operation,
    String url,
  ) async {
    attachments.remove(operation.record);
    final uploaded = operation.withPayload({
      ...operation.payload,
      'remoteUrl': url,
    });
    final index = outbox.indexWhere((o) => o.opId == operation.opId);
    if (index >= 0) outbox[index] = uploaded;
    return uploaded;
  }

  @override
  Future<PendingOperation?> markSending(PendingOperation operation) async {
    final current = find(operation.opId);
    if (current == null) return null;
    replace(
      current,
      state: OperationState.sending,
      attempts: current.attempts + 1,
    );
    return find(operation.opId);
  }

  @override
  Future<void> markAccepted(
    PendingOperation operation, {
    required int version,
  }) async {
    outbox.removeWhere((o) => o.opId == operation.opId);
    if (operation.kind == ChangeKind.delete) {
      versions.remove(operation.record);
      records.remove(operation.record);
      return;
    }
    versions[operation.record] = version;
    for (final later in outbox.where((o) => o.record == operation.record)) {
      replace(later, baseVersion: version);
    }
  }

  @override
  Future<void> markRetry(
    PendingOperation operation, {
    required DateTime nextAttemptAt,
    required String error,
  }) async {
    replace(
      operation,
      state: OperationState.pending,
      nextAttemptAt: nextAttemptAt,
    );
    errors[operation.opId] = error;
  }

  @override
  Future<void> markConflict(
    PendingOperation operation,
    RemoteRecord remote,
  ) async {
    replace(operation, state: OperationState.conflict);
    conflicts[operation.opId] = remote;
  }

  @override
  Future<void> markFailed(
    PendingOperation operation, {
    required String error,
  }) async {
    replace(operation, state: OperationState.failed);
    errors[operation.opId] = error;
  }

  @override
  Future<String?> readCursor() async => cursor;

  @override
  Future<void> applyRemote(
    List<RemoteRecord> changes, {
    required String cursor,
  }) async {
    for (final change in changes) {
      if (outbox.any((o) => o.record == change.record)) continue;
      if ((versions[change.record] ?? 0) >= change.version) continue;
      if (change.isDeleted) {
        versions.remove(change.record);
        records.remove(change.record);
      } else {
        versions[change.record] = change.version;
        records[change.record] = change.payload!;
      }
    }
    this.cursor = cursor;
  }
}
