import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';

part 'sync_event.dart';
part 'sync_state.dart';

/// Runs one sync round, usually `SyncEngine.sync`.
typedef SyncRunner = Future<SyncReport> Function();

/// Decides when to sync and tells the screens how it went.
///
/// A round starts when the app starts, every `interval`, when a local change
/// is saved and when the user asks for one. Rounds never overlap: a request
/// made during a round starts one more round when it ends, so a change saved
/// while sending is not left waiting for the timer.
class SyncBloc extends Bloc<SyncEvent, SyncState> {
  new({
    required this._sync,
    required this._outbox,
    this._clock = DateTime.now,
    this._interval = const Duration(seconds: 30),
  }) : super(const SyncState()) {
    on<SyncStarted>(_onStarted);
    on<SyncRequested>(_onRequested);
  }

  final SyncRunner _sync;
  final Stream<OutboxSummary> _outbox;
  final DateTime Function() _clock;
  final Duration _interval;

  Timer? _timer;
  bool _running = false;
  bool _again = false;
  final List<Completer<void>> _waiting = [];

  Future<void> _onStarted(SyncStarted event, Emitter<SyncState> emit) async {
    _timer ??= Timer.periodic(_interval, (_) => add(const SyncRequested()));
    add(const SyncRequested());

    await emit.forEach<OutboxSummary>(
      _outbox,
      onData: (outbox) {
        // A new local change goes out right away rather than at the next tick.
        if (outbox.pending > state.outbox.pending) add(const SyncRequested());
        return state.copyWith(outbox: outbox);
      },
    );
  }

  Future<void> _onRequested(
    SyncRequested event,
    Emitter<SyncState> emit,
  ) async {
    final done = event.done;
    if (done != null) _waiting.add(done);
    if (_running) {
      _again = true;
      return;
    }

    _running = true;
    try {
      do {
        _again = false;
        emit(state.copyWith(phase: SyncPhase.syncing));
        final report = await _sync();
        final reached = report.outcome != SyncOutcome.unavailable;
        emit(
          state.copyWith(
            phase: reached ? SyncPhase.idle : SyncPhase.offline,
            lastSyncedAt: reached ? _clock() : state.lastSyncedAt,
          ),
        );
      } while (_again);
    } on Object catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(phase: SyncPhase.error));
    } finally {
      _running = false;
      for (final completer in _waiting) {
        completer.complete();
      }
      _waiting.clear();
    }
  }

  /// Starts a round and completes when it ends, for pull to refresh.
  Future<void> syncNow() {
    final done = Completer<void>();
    add(SyncRequested(done: done));
    return done.future;
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
