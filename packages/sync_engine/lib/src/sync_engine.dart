import 'dart:async';

import 'package:sync_engine/src/models.dart';
import 'package:sync_engine/src/retry_policy.dart';
import 'package:sync_engine/src/sync_api.dart';
import 'package:sync_engine/src/sync_store.dart';

/// Sends the outbox to the server and applies the remote changes.
///
/// One round: recover interrupted sends, send every ready operation in order,
/// then receive the remote changes page by page.
final class SyncEngine {
  new({
    required this._store,
    required this._api,
    required this._clock,
    RetryPolicy? retryPolicy,
  }) : _retryPolicy = retryPolicy ?? RetryPolicy();

  final SyncStore _store;
  final SyncApi _api;
  final DateTime Function() _clock;
  final RetryPolicy _retryPolicy;

  Future<SyncReport>? _running;

  /// Runs one round. A call made while a round is running gets that round
  /// instead of starting another one.
  Future<SyncReport> sync() => _running ??= _run().whenComplete(() {
    _running = null;
  });

  Future<SyncReport> _run() async {
    await _store.recoverInterrupted();

    final sent = await _send();
    if (sent.outcome == SyncOutcome.unavailable) return sent.report();

    try {
      final received = await _receive();
      return sent.report(received: received);
    } on SyncUnavailable {
      return sent.report(outcome: SyncOutcome.unavailable);
    }
  }

  Future<_SendSummary> _send() async {
    final operations = await _store.operations();
    final now = _clock();
    final summary = _SendSummary();

    // Records that cannot send in this round. Their later operations wait,
    // so the server always receives the changes of a record in order.
    final blocked = <RecordKey>{};
    // Records whose `create` the server accepted in this round.
    final created = <RecordKey>{};

    bool waitsForParent(PendingOperation operation) {
      final parent = operation.parent;
      if (parent == null) return false;
      return operations.any(
        (other) =>
            other.record == parent &&
            other.kind == ChangeKind.create &&
            !created.contains(parent),
      );
    }

    for (final operation in operations) {
      if (blocked.contains(operation.record)) continue;

      final notReady =
          operation.state == OperationState.conflict ||
          operation.state == OperationState.failed ||
          (operation.nextAttemptAt?.isAfter(now) ?? false);
      if (notReady || waitsForParent(operation)) {
        blocked.add(operation.record);
        continue;
      }

      // Attempts grow before the request: from now on the repository treats
      // the operation as possibly applied and never changes it.
      final sending = await _store.markSending(operation);
      if (sending == null) continue;

      final PushResult result;
      try {
        result = await _api.push(await _upload(sending));
      } on SyncUnavailable catch (error) {
        await _store.markRetry(
          sending,
          nextAttemptAt: _clock().add(_retryPolicy.delayFor(sending.attempts)),
          error: error.message,
        );
        return summary..outcome = SyncOutcome.unavailable;
      }

      switch (result) {
        case Accepted(:final version):
          await _store.markAccepted(sending, version: version);
          summary.accepted++;
          if (sending.kind == ChangeKind.create) created.add(sending.record);
        case Conflict(:final remote):
          await _store.markConflict(sending, remote);
          summary.conflicts++;
          return summary..outcome = SyncOutcome.stopped;
        case Rejected(:final reason):
          await _store.markFailed(sending, error: reason);
          summary.rejected++;
          return summary..outcome = SyncOutcome.stopped;
      }
    }

    return summary;
  }

  /// Uploads the file of [operation] first, if it has one, so the record
  /// never reaches the server before its file.
  Future<PendingOperation> _upload(PendingOperation operation) async {
    final bytes = await _store.attachmentOf(operation);
    if (bytes == null) return operation;
    final url = await _api.upload(operation.record, bytes);
    return await _store.markUploaded(operation, url);
  }

  Future<int> _receive() async {
    var cursor = await _store.readCursor();
    var received = 0;
    while (true) {
      final page = await _api.pull(cursor: cursor);
      await _store.applyRemote(page.changes, cursor: page.cursor);
      received += page.changes.length;
      cursor = page.cursor;
      if (!page.hasMore) return received;
    }
  }
}

final class _SendSummary {
  SyncOutcome outcome = SyncOutcome.completed;
  int accepted = 0;
  int conflicts = 0;
  int rejected = 0;

  SyncReport report({int received = 0, SyncOutcome? outcome}) => SyncReport(
    outcome: outcome ?? this.outcome,
    accepted: accepted,
    conflicts: conflicts,
    rejected: rejected,
    received: received,
  );
}
