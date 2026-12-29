import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository plots;
  late DriftSyncStore store;
  late SyncActivity activity;

  final now = DateTime.utc(2026, 12, 29);

  setUp(() {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    plots = LocalPlotRepository(
      database: db,
      clock: () => now,
      newId: () => 'id-${++next}',
    );
    store = DriftSyncStore(database: db, clock: () => now);
    activity = SyncActivity(db);
  });

  tearDown(() => db.close());

  Future<void> createPlot(String name) => plots.createPlot(
    name: name,
    crop: 'Orange',
    boundary: const [
      GeoPoint(lng: -7.93, lat: 37.03),
      GeoPoint(lng: -7.92, lat: 37.03),
      GeoPoint(lng: -7.92, lat: 37.04),
    ],
    areaHa: 4.2,
  );

  test('counts the waiting changes by what they wait for', () async {
    expect(await activity.watch().first, const OutboxSummary());
    expect(const OutboxSummary().isEmpty, isTrue);

    await createPlot('A');
    await createPlot('B');
    await createPlot('C');
    final operations = await store.operations();
    await store.markSending(operations[0]);
    await store.markConflict(
      operations[1],
      const RemoteRecord(record: RecordKey('plot', 'id-3'), version: 2),
    );
    await store.markFailed(operations[2], error: 'invalid');

    final summary = await activity.watch().first;
    expect(summary, const OutboxSummary(pending: 1, conflicts: 1, failed: 1));
    expect(summary.isEmpty, isFalse);
  });

  test('emits again when the outbox changes', () async {
    final summaries = activity.watch();

    final expectation = expectLater(
      summaries,
      emitsInOrder([const OutboxSummary(), const OutboxSummary(pending: 1)]),
    );
    await Future<void>.delayed(Duration.zero);
    await createPlot('A');

    await expectation;
  });
}
