import 'dart:io';
import 'dart:math';

import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/demo/demo_sync_server.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_engine/sync_engine.dart';

void main() {
  late Directory directory;
  late DemoSyncServer demo;
  late DemoServerControls controls;
  final now = DateTime.utc(2026, 12, 29, 10);

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('demo_controls');
    demo = await DemoSyncServer.open(
      File('${directory.path}/server.json'),
      clock: () => now,
      latency: Duration.zero,
    );
    controls = DemoServerControls(demo, random: Random(1), clock: () => now);
  });

  tearDown(() => directory.deleteSync(recursive: true));

  test('changes how the server behaves', () {
    controls.settings = const DemoSettings(
      offline: true,
      failureRate: 0.3,
      latency: Duration(seconds: 2),
    );

    expect(
      controls.settings,
      const DemoSettings(
        offline: true,
        failureRate: 0.3,
        latency: Duration(seconds: 2),
      ),
    );
    expect(demo.server.offline, isTrue);
  });

  test('acts as another device on the plots of the server', () async {
    expect(controls.stats.records, 4);

    final renamed = await controls.renamePlotElsewhere();
    final visited = await controls.addVisitElsewhere();
    final deleted = await controls.deletePlotElsewhere();

    expect(renamed, isNotNull);
    expect(visited, isNotNull);
    expect(deleted, isNotNull);
    final changes = (await demo.pull()).changes;
    expect(changes.where((c) => c.record.type == 'visit'), isNotEmpty);
    expect(changes.last.isDeleted, isTrue);

    // The changes were saved with the server.
    final reopened = await DemoSyncServer.open(
      File('${directory.path}/server.json'),
      clock: () => now,
      latency: Duration.zero,
    );
    expect(reopened.server.liveRecords.length, demo.server.liveRecords.length);
  });

  test('says when there is no plot to change', () async {
    demo.server.liveRecords.keys.toList().forEach(
      demo.server.deleteFromOtherDevice,
    );

    expect(await controls.renamePlotElsewhere(), isNull);
    expect(await controls.deletePlotElsewhere(), isNull);
    expect(await controls.addVisitElsewhere(), isNull);
  });

  test('sets up a lost answer and a rejection', () async {
    controls
      ..loseNextAnswer()
      ..rejectNextChange();
    const operation = PendingOperation(
      seq: 1,
      opId: 'op-1',
      record: RecordKey('plot', 'mine'),
      kind: ChangeKind.create,
      payload: {'name': 'Mine'},
      baseVersion: 0,
      attempts: 1,
      state: OperationState.sending,
    );

    await expectLater(demo.push(operation), throwsA(isA<SyncUnavailable>()));
    expect(controls.stats.requests, greaterThan(0));
  });
}
