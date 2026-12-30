import 'package:meta/meta.dart';

/// Identifies a record on both sides: its type (`plot`, `visit`) and its id.
@immutable
final class RecordKey {
  const new(this.type, this.id);

  final String type;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is RecordKey && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => '$type/$id';
}

enum ChangeKind { create, update, delete }

/// Mirrors the outbox states of the local database.
enum OperationState { pending, sending, conflict, failed }

/// One local change waiting in the outbox.
final class PendingOperation {
  const new({
    required this.seq,
    required this.opId,
    required this.record,
    required this.kind,
    required this.payload,
    required this.baseVersion,
    required this.attempts,
    required this.state,
    this.nextAttemptAt,
    this.parent,
  });

  /// Sending order.
  final int seq;

  /// Lets the server ignore an operation it already applied.
  final String opId;
  final RecordKey record;
  final ChangeKind kind;
  final Map<String, Object?> payload;

  /// Server version the change was made on.
  final int baseVersion;

  /// Requests that may have reached the server.
  final int attempts;
  final OperationState state;

  /// Earliest time of the next attempt after a temporary failure.
  final DateTime? nextAttemptAt;

  /// Record that must exist on the server first, such as the plot of a visit.
  final RecordKey? parent;

  /// The same operation with another body.
  PendingOperation withPayload(Map<String, Object?> payload) =>
      PendingOperation(
        seq: seq,
        opId: opId,
        record: record,
        kind: kind,
        payload: payload,
        baseVersion: baseVersion,
        attempts: attempts,
        state: state,
        nextAttemptAt: nextAttemptAt,
        parent: parent,
      );

  @override
  String toString() => 'PendingOperation($seq, ${kind.name} $record)';
}

/// A record as the server has it. A null [payload] means it was deleted.
final class RemoteRecord {
  const new({required this.record, required this.version, this.payload});

  final RecordKey record;
  final int version;
  final Map<String, Object?>? payload;

  bool get isDeleted => payload == null;

  @override
  String toString() => 'RemoteRecord($record, v$version)';
}

/// A page of remote changes after a cursor.
final class ChangesPage {
  const new({
    required this.changes,
    required this.cursor,
    required this.hasMore,
  });

  final List<RemoteRecord> changes;

  /// Position to ask from next time. Saved together with the changes.
  final String cursor;
  final bool hasMore;
}

/// Answer of the server to one operation.
sealed class PushResult {
  const new();
}

final class Accepted extends PushResult {
  const new(this.version);

  /// New version of the record on the server.
  final int version;
}

/// The record changed on the server since [PendingOperation.baseVersion].
final class Conflict extends PushResult {
  const new(this.remote);

  final RemoteRecord remote;
}

/// The server refused the data. Sending it again would fail the same way.
final class Rejected extends PushResult {
  const new(this.reason);

  final String reason;
}

/// The server could not be reached, or failed in a way worth retrying.
final class SyncUnavailable implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'SyncUnavailable: $message';
}

enum SyncOutcome {
  /// Every ready operation was sent and the remote changes were received.
  completed,

  /// A conflict or a rejection ended the sending. Remote changes were still
  /// received.
  stopped,

  /// The server could not be reached. The round ended without receiving.
  unavailable,
}

/// Summary of one round.
final class SyncReport {
  const new({
    required this.outcome,
    this.accepted = 0,
    this.conflicts = 0,
    this.rejected = 0,
    this.received = 0,
  });

  final SyncOutcome outcome;
  final int accepted;
  final int conflicts;
  final int rejected;
  final int received;

  @override
  String toString() =>
      'SyncReport(${outcome.name}, accepted: $accepted, '
      'conflicts: $conflicts, rejected: $rejected, received: $received)';
}
