part of 'sync_bloc.dart';

enum SyncPhase {
  /// No round is running and the last one reached the server.
  idle,

  /// A round is running.
  syncing,

  /// The last round could not reach the server. It is retried later.
  offline,

  /// The last round failed for a reason other than the network.
  error,
}

final class SyncState extends Equatable {
  const new({
    this.phase = SyncPhase.idle,
    this.outbox = const OutboxSummary(),
    this.lastSyncedAt,
  });

  final SyncPhase phase;
  final OutboxSummary outbox;

  /// When a round last reached the server, or null if none has yet.
  final DateTime? lastSyncedAt;

  /// Whether some change needs the user: a conflict or a rejection.
  bool get needsAttention => outbox.conflicts > 0 || outbox.failed > 0;

  SyncState copyWith({
    SyncPhase? phase,
    OutboxSummary? outbox,
    DateTime? lastSyncedAt,
  }) => SyncState(
    phase: phase ?? this.phase,
    outbox: outbox ?? this.outbox,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );

  @override
  List<Object?> get props => [phase, outbox, lastSyncedAt];
}
