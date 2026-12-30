import 'dart:convert';

import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

void main() {
  const plot = RecordKey('plot', 'p1');
  const visit = RecordKey('visit', 'v1');

  late FakeSyncServer server;
  var seq = 0;

  PendingOperation operation(
    RecordKey record,
    ChangeKind kind, {
    int baseVersion = 0,
    Map<String, Object?> payload = const {},
    String? opId,
  }) {
    seq++;
    return PendingOperation(
      seq: seq,
      opId: opId ?? 'op-$seq',
      record: record,
      kind: kind,
      payload: payload,
      baseVersion: baseVersion,
      attempts: 1,
      state: OperationState.sending,
    );
  }

  setUp(() => server = FakeSyncServer());

  group('FakeSyncServer files', () {
    const photo = RecordKey('photo', 'ph1');

    test('keeps uploaded files until they are downloaded', () async {
      final url = await server.upload(photo, [7, 8]);

      expect(await server.download(url), [7, 8]);
      expect(() => server.download('fake://missing'), throwsStateError);
    });

    test('deletes photos with their visit', () async {
      await server.push(operation(plot, ChangeKind.create));
      await server.push(
        operation(visit, ChangeKind.create, payload: {'plotId': 'p1'}),
      );
      final url = await server.upload(photo, [1]);
      final created = await server.push(
        operation(
          photo,
          ChangeKind.create,
          payload: {'visitId': 'v1', 'remoteUrl': url},
        ),
      );
      expect(created, isA<Accepted>());

      expect(
        await server.push(operation(photo, ChangeKind.update, baseVersion: 1)),
        isA<Rejected>(),
      );

      server.deleteFromOtherDevice(plot);
      expect(server.liveRecords, isEmpty);
    });

    test('refuses a photo of a visit that does not exist', () async {
      final url = await server.upload(photo, [1]);

      final result = await server.push(
        operation(
          photo,
          ChangeKind.create,
          payload: {'visitId': 'gone', 'remoteUrl': url},
        ),
      );

      expect(result, isA<Conflict>());
    });

    test('remembers its files after a restart', () async {
      final files = MemoryFileStorage();
      final first = FakeSyncServer(files: files);
      final url = await first.upload(photo, [5]);

      final second = FakeSyncServer.fromJson(first.toJson(), files: files);
      await second.push(operation(plot, ChangeKind.create));
      await second.push(
        operation(visit, ChangeKind.create, payload: {'plotId': 'p1'}),
      );

      expect(
        await second.push(
          operation(
            photo,
            ChangeKind.create,
            payload: {'visitId': 'v1', 'remoteUrl': url},
          ),
        ),
        isA<Accepted>(),
      );
      expect(await second.download(url), [5]);
    });
  });

  group('FakeSyncServer', () {
    test('applies an operation id only once', () async {
      final create = operation(plot, ChangeKind.create);

      final first = await server.push(create);
      final again = await server.push(create);

      expect(first, isA<Accepted>().having((a) => a.version, 'version', 1));
      expect(identical(first, again), isTrue);
      expect(server.recordOf(plot)!.version, 1);
    });

    test('answers with a conflict when the base version is old', () async {
      await server.push(operation(plot, ChangeKind.create));
      server.editFromOtherDevice(plot, {'name': 'Theirs'});

      final result = await server.push(
        operation(plot, ChangeKind.update, baseVersion: 1),
      );

      expect(
        result,
        isA<Conflict>().having((c) => c.remote.version, 'version', 2),
      );
    });

    test('rejects an update of a record it never had', () async {
      final result = await server.push(operation(plot, ChangeKind.update));

      expect(result, isA<Rejected>());
    });

    test('accepts deleting a record that is already gone', () async {
      final result = await server.push(operation(plot, ChangeKind.delete));

      expect(result, isA<Accepted>());
    });

    test('deletes the visits together with their plot', () async {
      await server.push(operation(plot, ChangeKind.create));
      await server.push(
        operation(visit, ChangeKind.create, payload: {'plotId': 'p1'}),
      );

      await server.push(operation(plot, ChangeKind.delete, baseVersion: 1));

      expect(server.liveRecords, isEmpty);
    });

    test('refuses a visit whose plot does not exist', () async {
      final result = await server.push(
        operation(visit, ChangeKind.create, payload: {'plotId': 'p1'}),
      );

      expect(
        result,
        isA<Conflict>().having((c) => c.remote.isDeleted, 'deleted', isTrue),
      );
    });

    test('applies the change before losing the answer', () async {
      server.loseNextResponses();

      await expectLater(
        server.push(operation(plot, ChangeKind.create)),
        throwsA(isA<SyncUnavailable>()),
      );
      expect(server.liveRecords, contains(plot));
    });

    test('fails every request while offline', () async {
      server.offline = true;

      await expectLater(server.pull(), throwsA(isA<SyncUnavailable>()));
    });

    test('pages the changes after a cursor', () async {
      final paged = FakeSyncServer(pageSize: 2);
      for (var i = 0; i < 3; i++) {
        paged.editFromOtherDevice(RecordKey('plot', 'p$i'), {});
      }

      final first = await paged.pull();
      final second = await paged.pull(cursor: first.cursor);

      expect(first.changes, hasLength(2));
      expect(first.hasMore, isTrue);
      expect(second.changes, hasLength(1));
      expect(second.hasMore, isFalse);
    });

    test('waits the configured latency', () async {
      server.latency = const Duration(milliseconds: 20);
      final watch = Stopwatch()..start();

      await server.pull();

      expect(watch.elapsed, greaterThanOrEqualTo(server.latency));
    });

    test('recreates a record that was deleted', () async {
      await server.push(operation(plot, ChangeKind.create));
      server.deleteFromOtherDevice(plot);

      final result = await server.push(operation(plot, ChangeKind.create));

      expect(result, isA<Accepted>().having((a) => a.version, 'version', 3));
    });
  });

  group('models', () {
    test('describe themselves for test failures', () {
      expect(plot.toString(), 'plot/p1');
      expect(
        operation(plot, ChangeKind.create).toString(),
        contains('create plot/p1'),
      );
      expect(
        const RemoteRecord(record: plot, version: 2).toString(),
        'RemoteRecord(plot/p1, v2)',
      );
      expect(const SyncUnavailable('down').toString(), 'SyncUnavailable: down');
      expect(
        const SyncReport(outcome: SyncOutcome.completed).toString(),
        contains('completed'),
      );
    });
  });

  group('saved as JSON', () {
    test('keeps its records, its log and its answers', () async {
      await server.push(
        operation(plot, ChangeKind.create, payload: {'name': 'A'}, opId: 'a'),
      );
      await server.push(
        operation(visit, ChangeKind.create, payload: {'plotId': 'p1'}),
      );
      await server.push(operation(plot, ChangeKind.update, opId: 'stale'));
      server.rejectNext('invalid');
      await server.push(operation(plot, ChangeKind.update, opId: 'bad'));
      server.deleteFromOtherDevice(visit);

      // The JSON goes through a string, as when it is stored in a file.
      final restored = FakeSyncServer.fromJson(
        jsonDecode(jsonEncode(server.toJson())) as Map<String, Object?>,
      );

      expect(restored.liveRecords.keys, [plot]);
      expect(restored.recordOf(visit)!.isDeleted, isTrue);
      final page = await restored.pull();
      expect(page.changes, hasLength(3));
      final replay = await restored.push(operation(plot, ChangeKind.update));
      expect(replay, isA<Conflict>());
      expect(
        await restored.push(operation(plot, ChangeKind.create, opId: 'a')),
        isA<Accepted>().having((a) => a.version, 'version', 1),
      );
      expect(
        await restored.push(operation(plot, ChangeKind.update, opId: 'stale')),
        isA<Conflict>().having((c) => c.remote.version, 'remote', 1),
      );
      expect(
        await restored.push(operation(plot, ChangeKind.update, opId: 'bad')),
        isA<Rejected>().having((r) => r.reason, 'reason', 'invalid'),
      );
    });

    test('fails on an unknown answer', () {
      expect(
        () => FakeSyncServer.fromJson({
          'log': <Object?>[],
          'results': {
            'x': {'type': 'teleported'},
          },
        }),
        throwsFormatException,
      );
    });
  });
}
