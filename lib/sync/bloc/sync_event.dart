part of 'sync_bloc.dart';

sealed class SyncEvent extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// Starts the timer, watches the outbox and runs the first round.
final class SyncStarted extends SyncEvent {
  const new();
}

/// Asks for a round now.
final class SyncRequested extends SyncEvent {
  const new({this.done});

  /// Completed when the round, or the one that takes its place, ends.
  final Completer<void>? done;
}
