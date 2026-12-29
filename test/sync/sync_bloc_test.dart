import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_engine/sync_engine.dart';

void main() {
  final now = DateTime.utc(2026, 12, 29, 10);
  const completed = SyncReport(outcome: SyncOutcome.completed);
  const unavailable = SyncReport(outcome: SyncOutcome.unavailable);

  late StreamController<OutboxSummary> outbox;
  late int rounds;
  late Future<SyncReport> Function() answer;

  setUp(() {
    outbox = StreamController<OutboxSummary>.broadcast();
    rounds = 0;
    answer = () async => completed;
  });

  tearDown(() => outbox.close());

  SyncBloc build({Duration interval = const Duration(hours: 1)}) => SyncBloc(
    sync: () {
      rounds++;
      return answer();
    },
    outbox: outbox.stream,
    clock: () => now,
    interval: interval,
  );

  group('SyncBloc', () {
    test('starts idle and empty', () {
      expect(build().state, const SyncState());
      expect(const SyncState().needsAttention, isFalse);
    });

    blocTest<SyncBloc, SyncState>(
      'runs a round when it starts',
      build: build,
      act: (bloc) => bloc.add(const SyncStarted()),
      expect: () => [
        const SyncState(phase: SyncPhase.syncing),
        SyncState(lastSyncedAt: now),
      ],
      verify: (_) => expect(rounds, 1),
    );

    blocTest<SyncBloc, SyncState>(
      'is offline when the server cannot be reached',
      setUp: () => answer = () async => unavailable,
      build: build,
      act: (bloc) => bloc.add(const SyncRequested()),
      expect: () => [
        const SyncState(phase: SyncPhase.syncing),
        const SyncState(phase: SyncPhase.offline),
      ],
    );

    blocTest<SyncBloc, SyncState>(
      'reports an unexpected failure',
      setUp: () => answer = () async => throw StateError('broken'),
      build: build,
      act: (bloc) => bloc.add(const SyncRequested()),
      expect: () => [
        const SyncState(phase: SyncPhase.syncing),
        const SyncState(phase: SyncPhase.error),
      ],
      errors: () => [isA<StateError>()],
    );

    blocTest<SyncBloc, SyncState>(
      'shows the outbox and syncs when a new change waits',
      build: build,
      act: (bloc) async {
        bloc.add(const SyncStarted());
        await Future<void>.delayed(Duration.zero);
        outbox.add(const OutboxSummary(conflicts: 1));
        await Future<void>.delayed(Duration.zero);
        outbox.add(const OutboxSummary(pending: 2, conflicts: 1));
        await Future<void>.delayed(Duration.zero);
      },
      verify: (bloc) {
        expect(
          bloc.state.outbox,
          const OutboxSummary(pending: 2, conflicts: 1),
        );
        expect(bloc.state.needsAttention, isTrue);
        expect(rounds, 2, reason: 'one at start, one for the new change');
      },
    );

    test('runs one more round when asked during a round', () async {
      final first = Completer<SyncReport>();
      answer = () => rounds == 1 ? first.future : Future.syncValue(completed);
      final bloc = build()..add(const SyncRequested());
      await Future<void>.delayed(Duration.zero);

      bloc
        ..add(const SyncRequested())
        ..add(const SyncRequested());
      await Future<void>.delayed(Duration.zero);
      expect(rounds, 1, reason: 'rounds never overlap');

      first.complete(completed);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(rounds, 2, reason: 'the requests during the first round ran once');
      expect(bloc.state.phase, SyncPhase.idle);
      await bloc.close();
    });

    test('syncNow completes when the round ends', () async {
      final bloc = build();

      await bloc.syncNow();

      expect(rounds, 1);
      expect(bloc.state.lastSyncedAt, now);
      await bloc.close();
    });

    test('syncs again on every tick of the timer', () async {
      final bloc = build(interval: const Duration(milliseconds: 20))
        ..add(const SyncStarted());

      await Future<void>.delayed(const Duration(milliseconds: 70));
      await bloc.close();
      final afterClose = rounds;
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(afterClose, greaterThanOrEqualTo(3));
      expect(rounds, afterClose, reason: 'closing stops the timer');
    });
  });
}
