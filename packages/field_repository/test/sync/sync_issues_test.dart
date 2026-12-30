import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository plots;
  late DriftSyncStore store;
  late SyncIssues issues;

  final now = DateTime.utc(2026, 12, 29, 10);
  const plotKey = RecordKey('plot', 'id-1');

  setUp(() {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    String newId() => 'id-${++next}';
    plots = LocalPlotRepository(database: db, clock: () => now, newId: newId);
    store = DriftSyncStore(database: db, clock: () => now);
    issues = SyncIssues(database: db, newId: newId);
  });

  tearDown(() => db.close());

  // The plot takes id-1 and its operation id-2.
  Future<Plot> createPlot() => plots.createPlot(
    name: 'North field',
    crop: 'Citrus',
    boundary: const [
      GeoPoint(lng: -7.93, lat: 37.03),
      GeoPoint(lng: -7.92, lat: 37.03),
      GeoPoint(lng: -7.92, lat: 37.04),
    ],
    areaHa: 4.2,
  );

  Future<PendingOperation> nextOperation() async =>
      (await store.operations()).single;

  Future<void> reject() async =>
      await store.markFailed(await nextOperation(), error: 'Name is taken');

  Future<void> accept() async {
    final sending = await store.markSending(await nextOperation());
    await store.markAccepted(sending!, version: 1);
  }

  test('lists conflicts and rejections in order', () async {
    expect(await issues.watch().first, isEmpty);

    await createPlot();
    await reject();
    final rejected = (await issues.watch().first).single;
    expect(rejected.kind, SyncIssueKind.rejected);
    expect(rejected.record, plotKey);
    expect(rejected.change, ChangeKind.create);
    expect(rejected.local['name'], 'North field');
    expect(rejected.error, 'Name is taken');
    expect(rejected.canDiscard, isTrue);

    await issues.retry(rejected.opId);
    await store.markConflict(
      await nextOperation(),
      const RemoteRecord(record: plotKey, version: 2, payload: {'name': 'X'}),
    );

    final conflict = (await issues.watch().first).single;
    expect(conflict.kind, SyncIssueKind.conflict);
    expect(conflict.remote, {'name': 'X'});
    expect(conflict.remoteVersion, 2);
    expect(conflict.canDiscard, isFalse);
  });

  test('retries a rejected change as a new operation', () async {
    await createPlot();
    await reject();
    final rejected = (await issues.watch().first).single;

    await issues.retry(rejected.opId);

    final operation = await nextOperation();
    expect(operation.opId, isNot(rejected.opId));
    expect(operation.state, OperationState.pending);
    expect(operation.attempts, 0);
    expect(await issues.watch().first, isEmpty);
  });

  test('discarding a rejected create removes the record', () async {
    await createPlot();
    await reject();

    await issues.discard((await issues.watch().first).single.opId);

    expect(await db.select(db.plots).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('discarding a rejected delete brings the record back', () async {
    final plot = await createPlot();
    await accept();
    await plots.deletePlot(plot.id);
    await reject();

    await issues.discard((await issues.watch().first).single.opId);

    final restored = (await plots.watchPlots().first).single;
    expect(restored.syncStatus, SyncStatus.synced);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('a rejected update can only be retried', () async {
    final plot = await createPlot();
    await accept();
    await plots.updatePlot(plot);
    await reject();
    final rejected = (await issues.watch().first).single;

    expect(rejected.canDiscard, isFalse);
    await expectLater(issues.discard(rejected.opId), throwsStateError);
    await expectLater(issues.retry('missing'), throwsStateError);
  });
}
