import 'dart:async';
import 'dart:math';

import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

import 'support/in_memory_sync_store.dart';

/// Always returns the largest value, so every wait is its ceiling.
final class _MaxRandom implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  double nextDouble() => 1;

  @override
  bool nextBool() => true;
}

/// Lets a test decide when each push finishes.
final class _GatedApi with _NoFiles implements SyncApi {
  final pushes = <PendingOperation>[];
  final gate = Completer<void>();

  @override
  Future<PushResult> push(PendingOperation operation) async {
    pushes.add(operation);
    await gate.future;
    return const Accepted(1);
  }

  @override
  Future<ChangesPage> pull({String? cursor}) async =>
      const ChangesPage(changes: [], cursor: '0', hasMore: false);
}

void main() {
  const plot = RecordKey('plot', 'p1');
  const otherPlot = RecordKey('plot', 'p2');
  const visit = RecordKey('visit', 'v1');

  late DateTime now;
  late InMemorySyncStore store;
  late FakeSyncServer server;
  late SyncEngine engine;

  setUp(() {
    now = DateTime.utc(2026, 12, 29, 10);
    store = InMemorySyncStore();
    server = FakeSyncServer();
    engine = SyncEngine(
      store: store,
      api: server,
      clock: () => now,
      retryPolicy: RetryPolicy(random: _MaxRandom()),
    );
  });

  group('sending', () {
    test('sends every operation in order and stores the versions', () async {
      store
        ..queue(plot, ChangeKind.create, payload: {'name': 'North'})
        ..queue(plot, ChangeKind.update, payload: {'name': 'South'});

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.completed);
      expect(report.accepted, 2);
      expect(store.outbox, isEmpty);
      expect(store.versions[plot], 2);
      expect(server.recordOf(plot)!.payload, {'name': 'South'});
    });

    test('rebases the next operation on the version just accepted', () async {
      store
        ..queue(plot, ChangeKind.create)
        ..queue(plot, ChangeKind.update);

      await engine.sync();

      // The update was queued on version 0. Sent as it was, the server
      // would have answered with a conflict.
      expect(server.recordOf(plot)!.version, 2);
    });

    test('counts the attempt before the request is made', () async {
      final api = _GatedApi();
      final gated = SyncEngine(store: store, api: api, clock: () => now);
      final queued = store.queue(plot, ChangeKind.create);

      final round = gated.sync();
      await pumpEventQueue();

      expect(api.pushes.single.attempts, 1);
      expect(store.find(queued.opId)!.attempts, 1);
      expect(store.find(queued.opId)!.state, OperationState.sending);
      api.gate.complete();
      await round;
    });

    test('marks deletions as done without keeping a version', () async {
      store.queue(plot, ChangeKind.create);
      await engine.sync();
      store.queue(plot, ChangeKind.delete);

      await engine.sync();

      expect(store.versions, isNot(contains(plot)));
      expect(server.liveRecords, isEmpty);
    });
  });

  group('temporary failures', () {
    test('keep the operation and end the round without receiving', () async {
      final queued = store.queue(plot, ChangeKind.create);
      server.offline = true;

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.unavailable);
      final operation = store.find(queued.opId)!;
      expect(operation.state, OperationState.pending);
      expect(operation.attempts, 1);
      expect(operation.nextAttemptAt, now.add(const Duration(seconds: 2)));
      expect(store.errors[queued.opId], 'No connection');
      expect(server.requests, 1);
    });

    test('wait longer after every failed attempt', () async {
      final queued = store.queue(plot, ChangeKind.create);
      server.failureRate = 1;

      final waits = <Duration>[];
      for (var i = 0; i < 4; i++) {
        await engine.sync();
        final next = store.find(queued.opId)!.nextAttemptAt!;
        waits.add(next.difference(now));
        now = next;
      }

      expect(waits, const [
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 8),
        Duration(seconds: 16),
      ]);
    });

    test('are not retried before their time', () async {
      store.queue(plot, ChangeKind.create);
      server.offline = true;
      await engine.sync();
      server.offline = false;
      final requests = server.requests;

      await engine.sync();
      expect(server.requests, requests + 1, reason: 'only the pull');
      expect(store.outbox, hasLength(1));

      now = now.add(const Duration(seconds: 2));
      await engine.sync();
      expect(store.outbox, isEmpty);
    });

    test('do not duplicate a change whose answer was lost', () async {
      store.queue(plot, ChangeKind.create, payload: {'name': 'North'});
      server.loseNextResponses();

      await engine.sync();
      expect(server.liveRecords, hasLength(1), reason: 'applied once');
      expect(store.outbox.single.attempts, 1);

      now = now.add(const Duration(minutes: 1));
      final report = await engine.sync();

      expect(report.accepted, 1);
      expect(store.outbox, isEmpty);
      expect(server.recordOf(plot)!.version, 1);
    });

    test('send again what a closed app left as sending', () async {
      final queued = store.queue(plot, ChangeKind.create);
      store.replace(queued, state: OperationState.sending, attempts: 1);

      await engine.sync();

      expect(store.outbox, isEmpty);
      expect(server.liveRecords, contains(plot));
    });
  });

  group('conflicts and rejections', () {
    test('a conflict keeps the server copy and stops sending', () async {
      store.queue(plot, ChangeKind.create);
      await engine.sync();
      server.editFromOtherDevice(plot, {'name': 'Theirs'});
      final update = store.queue(plot, ChangeKind.update);
      store.queue(otherPlot, ChangeKind.create);

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.stopped);
      expect(report.conflicts, 1);
      expect(store.find(update.opId)!.state, OperationState.conflict);
      expect(store.conflicts[update.opId]!.payload, {'name': 'Theirs'});
      expect(server.liveRecords, isNot(contains(otherPlot)));
    });

    test('remote changes are still received after a conflict', () async {
      store.queue(plot, ChangeKind.create);
      await engine.sync();
      server
        ..editFromOtherDevice(plot, {'name': 'Theirs'})
        ..editFromOtherDevice(otherPlot, {'name': 'New'});
      store.queue(plot, ChangeKind.update);

      final report = await engine.sync();

      expect(report.received, greaterThan(0));
      expect(store.records[otherPlot], {'name': 'New'});
    });

    test('an old conflict does not stop the other records', () async {
      final stuck = store.queue(plot, ChangeKind.create);
      store
        ..replace(stuck, state: OperationState.conflict, attempts: 1)
        ..queue(plot, ChangeKind.update)
        ..queue(otherPlot, ChangeKind.create);

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.completed);
      expect(server.liveRecords.keys, [otherPlot]);
      expect(store.outbox.map((o) => o.record), [plot, plot]);
    });

    test('a rejection marks the operation as failed', () async {
      final queued = store.queue(plot, ChangeKind.create);
      server.rejectNext('name is required');

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.stopped);
      expect(report.rejected, 1);
      expect(store.find(queued.opId)!.state, OperationState.failed);
      expect(store.errors[queued.opId], 'name is required');
    });
  });

  group('order between records', () {
    test('a visit waits until its plot exists on the server', () async {
      store
        ..queue(plot, ChangeKind.create)
        ..queue(
          visit,
          ChangeKind.create,
          payload: {'plotId': 'p1'},
          parent: plot,
        );
      server.offline = true;
      await engine.sync();
      server.offline = false;

      // The plot is waiting for its retry, so the visit must wait too.
      await engine.sync();
      expect(server.liveRecords, isEmpty);

      now = now.add(const Duration(seconds: 2));
      await engine.sync();
      expect(server.liveRecords.keys, unorderedEquals([plot, visit]));
    });

    test('a visit is sent in the same round as its new plot', () async {
      store
        ..queue(plot, ChangeKind.create)
        ..queue(
          visit,
          ChangeKind.create,
          payload: {'plotId': 'p1'},
          parent: plot,
        );

      final report = await engine.sync();

      expect(report.accepted, 2);
    });
  });

  group('files', () {
    const photo = RecordKey('photo', 'ph1');

    void queuePhoto() {
      store
        ..queue(plot, ChangeKind.create)
        ..queue(
          visit,
          ChangeKind.create,
          payload: {'plotId': 'p1'},
          parent: plot,
        )
        ..queue(
          photo,
          ChangeKind.create,
          payload: {'visitId': 'v1'},
          parent: visit,
        )
        ..attachments[photo] = [1, 2, 3];
    }

    test('a photo reaches the server after its file', () async {
      queuePhoto();

      final report = await engine.sync();

      expect(report.accepted, 3);
      final stored = server.recordOf(photo)!.payload!;
      expect(stored['remoteUrl'], isNotNull);
      expect(await server.download(stored['remoteUrl']! as String), [1, 2, 3]);
      expect(store.attachments, isEmpty);
    });

    test('an upload that fails waits for its retry', () async {
      store
        ..queue(photo, ChangeKind.create, payload: {'visitId': 'v1'})
        ..attachments[photo] = [1];
      server.offline = true;

      final report = await engine.sync();

      expect(report.outcome, SyncOutcome.unavailable);
      expect(store.attachments, contains(photo));
      expect(store.outbox.single.nextAttemptAt, isNotNull);
    });

    test('a photo without its file is rejected', () async {
      queuePhoto();
      store.attachments.clear();

      final report = await engine.sync();

      expect(report.rejected, 1);
      expect(store.errors.values.single, contains('file'));
    });
  });

  group('receiving', () {
    test('reads every page and keeps the last cursor', () async {
      final paged = FakeSyncServer(pageSize: 2);
      final reader = SyncEngine(store: store, api: paged, clock: () => now);
      for (var i = 0; i < 5; i++) {
        paged.editFromOtherDevice(RecordKey('plot', 'p$i'), {'n': i});
      }

      final report = await reader.sync();

      expect(report.received, 5);
      expect(store.records, hasLength(5));
      expect(store.cursor, '5');
    });

    test('continues from the saved cursor', () async {
      server.editFromOtherDevice(plot, {'name': 'One'});
      await engine.sync();
      server.editFromOtherDevice(otherPlot, {'name': 'Two'});

      final report = await engine.sync();

      expect(report.received, 1);
    });

    test('leaves records with local changes for the push', () async {
      store.queue(plot, ChangeKind.create);
      server.offline = true;
      await engine.sync();
      server
        ..offline = false
        ..editFromOtherDevice(plot, {'name': 'Theirs'});

      await engine.sync();

      expect(store.records, isNot(contains(plot)));
    });

    test('reports a lost connection while receiving', () async {
      final flaky = _FailingPullApi();
      final reader = SyncEngine(store: store, api: flaky, clock: () => now);

      final report = await reader.sync();

      expect(report.outcome, SyncOutcome.unavailable);
    });
  });

  group('sync', () {
    test('never runs two rounds at the same time', () async {
      final api = _GatedApi();
      final gated = SyncEngine(store: store, api: api, clock: () => now);
      store.queue(plot, ChangeKind.create);

      final first = gated.sync();
      final second = gated.sync();
      await pumpEventQueue();
      api.gate.complete();

      expect(identical(await first, await second), isTrue);
      expect(api.pushes, hasLength(1));
    });

    test('starts a new round once the previous one ended', () async {
      await engine.sync();
      store.queue(plot, ChangeKind.create);

      await engine.sync();

      expect(store.outbox, isEmpty);
    });
  });

  group('RetryPolicy', () {
    test('doubles the ceiling up to five minutes', () {
      final policy = RetryPolicy();

      expect(policy.ceilingFor(1), const Duration(seconds: 2));
      expect(policy.ceilingFor(2), const Duration(seconds: 4));
      expect(policy.ceilingFor(8), const Duration(seconds: 256));
      expect(policy.ceilingFor(9), const Duration(minutes: 5));
      expect(policy.ceilingFor(1000), const Duration(minutes: 5));
    });

    test('picks a random wait below the ceiling', () {
      final policy = RetryPolicy(random: Random(7));

      for (var attempts = 1; attempts < 20; attempts++) {
        final delay = policy.delayFor(attempts);
        expect(delay, lessThanOrEqualTo(policy.ceilingFor(attempts)));
        expect(delay, greaterThanOrEqualTo(Duration.zero));
      }
    });
  });
}

final class _FailingPullApi with _NoFiles implements SyncApi {
  @override
  Future<PushResult> push(PendingOperation operation) async =>
      const Accepted(1);

  @override
  Future<ChangesPage> pull({String? cursor}) async =>
      throw const SyncUnavailable('No connection');
}

/// For test servers that never receive files.
mixin _NoFiles implements SyncApi {
  @override
  Future<String> upload(RecordKey record, List<int> bytes) =>
      throw UnimplementedError();

  @override
  Future<List<int>> download(String url) => throw UnimplementedError();
}
