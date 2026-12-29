import 'dart:io';

import 'package:fieldlog/demo/demo_sync_server.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_engine/sync_engine.dart';

void main() {
  late Directory directory;
  late File file;
  final now = DateTime.utc(2026, 12, 29);

  setUp(() {
    directory = Directory.systemTemp.createTempSync('demo_server');
    file = File('${directory.path}/server.json');
  });

  tearDown(() => directory.deleteSync(recursive: true));

  Future<DemoSyncServer> open() =>
      DemoSyncServer.open(file, clock: () => now, latency: Duration.zero);

  test('starts with the demo plots of Faro', () async {
    final server = await open();

    final page = await server.pull();

    expect(page.changes, hasLength(4));
    expect(page.changes.map((c) => c.record.type), everyElement('plot'));
    expect(page.changes.first.payload!['areaHa'], greaterThan(0));
    expect(file.existsSync(), isTrue);
  });

  test('keeps its data after a restart', () async {
    final first = await open();
    final result = await first.push(
      const PendingOperation(
        seq: 1,
        opId: 'op-1',
        record: RecordKey('plot', 'mine'),
        kind: ChangeKind.create,
        payload: {'name': 'Mine'},
        baseVersion: 0,
        attempts: 1,
        state: OperationState.sending,
      ),
    );
    expect(result, isA<Accepted>());

    final second = await open();

    expect(second.server.liveRecords, hasLength(5));
    expect((await second.pull()).changes, hasLength(5));
  });

  test('starts again from the demo plots if its file is broken', () async {
    file.writeAsStringSync('{not json');

    final server = await open();

    expect(server.server.liveRecords, hasLength(4));
  });
}
