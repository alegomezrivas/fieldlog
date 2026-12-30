import 'dart:math';

import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

/// Always returns the largest value, so every wait is its ceiling.
final class _MaxRandom implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  double nextDouble() => 1;

  @override
  bool nextBool() => true;
}

/// Runs a callback in the middle of a push, as the user or a crash would.
final class _InterruptingApi implements SyncApi {
  new(this._server, this._during);

  final FakeSyncServer _server;
  Future<void> Function()? _during;

  @override
  Future<PushResult> push(PendingOperation operation) async {
    final result = await _server.push(operation);
    final during = _during;
    _during = null;
    await during?.call();
    return result;
  }

  @override
  Future<ChangesPage> pull({String? cursor}) => _server.pull(cursor: cursor);

  @override
  Future<String> upload(RecordKey record, List<int> bytes) =>
      _server.upload(record, bytes);

  @override
  Future<List<int>> download(String url) => _server.download(url);
}

void main() {
  late DateTime now;
  late FieldDatabase db;
  late FakeSyncServer server;
  late LocalPlotRepository plots;
  late LocalVisitRepository visits;
  late DriftSyncStore store;
  late ConflictResolver resolver;
  late SyncEngine engine;

  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];
  const plotKey = RecordKey('plot', 'id-1');

  setUp(() {
    now = DateTime.utc(2026, 12, 29, 10);
    db = FieldDatabase(NativeDatabase.memory());
    server = FakeSyncServer();
    var next = 0;
    String newId() => 'id-${++next}';
    DateTime clock() => now;
    plots = LocalPlotRepository(database: db, clock: clock, newId: newId);
    visits = LocalVisitRepository(database: db, clock: clock, newId: newId);
    store = DriftSyncStore(database: db, clock: clock);
    resolver = ConflictResolver(database: db, newId: newId);
    engine = SyncEngine(store: store, api: server, clock: clock);
  });

  tearDown(() => db.close());

  // The plot takes id-1 and its operation id-2.
  Future<Plot> createPlot([String name = 'North field']) => plots.createPlot(
    name: name,
    crop: 'Orange',
    boundary: boundary,
    areaHa: 4.2,
  );

  Plot renamed(Plot plot, String name) => Plot(
    id: plot.id,
    name: name,
    crop: plot.crop,
    boundary: plot.boundary,
    areaHa: plot.areaHa,
    version: plot.version,
    updatedAt: plot.updatedAt,
    syncStatus: plot.syncStatus,
  );

  Future<PlotRow> localPlot() => db.select(db.plots).getSingle();

  String? serverName() => server.recordOf(plotKey)?.payload?['name'] as String?;

  test('changes saved offline reach the server when it comes back', () async {
    final plot = await createPlot();
    await plots.updatePlot(renamed(plot, 'South field'));
    server.offline = true;

    expect((await engine.sync()).outcome, SyncOutcome.unavailable);

    server.offline = false;
    now = now.add(const Duration(minutes: 5));
    await engine.sync();

    expect(serverName(), 'South field');
    expect((await localPlot()).version, 1);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('a change made while sending goes out in the next round', () async {
    final plot = await createPlot();
    engine = SyncEngine(
      store: store,
      api: _InterruptingApi(
        server,
        () => plots.updatePlot(renamed(plot, 'Edited while sending')),
      ),
      clock: () => now,
    );

    await engine.sync();
    expect(serverName(), 'North field');

    await engine.sync();
    expect(serverName(), 'Edited while sending');
    expect(server.recordOf(plotKey)!.version, 2);
  });

  test('a send cut by a closed app is not duplicated', () async {
    await createPlot();
    final crashing = SyncEngine(
      store: store,
      api: _InterruptingApi(
        server,
        () async => throw StateError('the app was closed'),
      ),
      clock: () => now,
    );
    await expectLater(crashing.sync(), throwsStateError);
    expect((await db.select(db.outbox).getSingle()).state, OutboxState.sending);

    await engine.sync();

    expect(server.liveRecords, hasLength(1));
    expect(server.recordOf(plotKey)!.version, 1);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('repeated server errors wait before each new attempt', () async {
    engine = SyncEngine(
      store: store,
      api: server,
      clock: () => now,
      retryPolicy: RetryPolicy(random: _MaxRandom()),
    );
    await createPlot();
    server.failureRate = 1;

    await engine.sync();
    await engine.sync();

    final waiting = await db.select(db.outbox).getSingle();
    expect(waiting.attempts, 1, reason: 'too early to retry');
    expect(waiting.nextAttemptAt, now.add(const Duration(seconds: 2)));

    server.failureRate = 0;
    now = now.add(const Duration(minutes: 5));
    await engine.sync();
    expect(server.liveRecords, hasLength(1));
  });

  test('a visit and its new plot reach the server in order', () async {
    await createPlot();
    await visits.createVisit(
      plotId: 'id-1',
      type: VisitType.observation,
      lat: 37.035,
      lng: -7.925,
      visitedAt: now,
    );

    final report = await engine.sync();

    expect(report.accepted, 2);
    expect(server.liveRecords, hasLength(2));
  });

  test('deleting a plot with unsent visits sends one delete', () async {
    await createPlot();
    await engine.sync();
    await visits.createVisit(
      plotId: 'id-1',
      type: VisitType.observation,
      lat: 37.035,
      lng: -7.925,
      visitedAt: now,
    );

    await plots.deletePlot('id-1');
    final report = await engine.sync();

    expect(report.accepted, 1);
    expect(server.liveRecords, isEmpty);
    expect(await db.select(db.plots).get(), isEmpty);
  });

  test('changes from another device are received', () async {
    final plot = await createPlot();
    await engine.sync();
    server.editFromOtherDevice(
      plotKey,
      renamed(plot, 'From the office').toPayload(),
    );

    await engine.sync();

    expect((await localPlot()).name, 'From the office');
    expect((await localPlot()).version, 2);
  });

  group('a remote change over a local one', () {
    late Plot plot;

    setUp(() async {
      plot = await createPlot();
      await engine.sync();
      server.editFromOtherDevice(plotKey, renamed(plot, 'Theirs').toPayload());
      await plots.updatePlot(renamed(plot, 'Mine'));
      await engine.sync();
    });

    test('becomes a conflict without losing either side', () async {
      expect((await localPlot()).name, 'Mine');
      expect(serverName(), 'Theirs');
      final watched = await plots.watchPlots().first;
      expect(watched.single.syncStatus, SyncStatus.conflict);
    });

    test('can keep the local data', () async {
      final pending = await resolver.pending();

      await resolver.keepMine(pending.single);
      await engine.sync();

      expect(serverName(), 'Mine');
      expect(server.recordOf(plotKey)!.version, 3);
      expect((await localPlot()).version, 3);
      expect(await resolver.pending(), isEmpty);
    });

    test('can keep the server data', () async {
      final pending = await resolver.pending();

      await resolver.keepTheirs(pending.single);
      await engine.sync();

      expect((await localPlot()).name, 'Theirs');
      expect((await localPlot()).version, 2);
      expect(await db.select(db.outbox).get(), isEmpty);
    });
  });

  group('a local edit of a record deleted on the server', () {
    setUp(() async {
      final plot = await createPlot();
      await engine.sync();
      server.deleteFromOtherDevice(plotKey);
      await plots.updatePlot(renamed(plot, 'Mine'));
      await engine.sync();
    });

    test('can bring the record back', () async {
      await resolver.keepMine((await resolver.pending()).single);
      await engine.sync();

      expect(serverName(), 'Mine');
      expect(server.liveRecords, hasLength(1));
    });

    test('can accept the deletion', () async {
      await resolver.keepTheirs((await resolver.pending()).single);

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await db.select(db.outbox).get(), isEmpty);
    });
  });

  test('keeping the server plot brings back its visits', () async {
    final plot = await createPlot();
    await visits.createVisit(
      plotId: 'id-1',
      type: VisitType.observation,
      lat: 37.035,
      lng: -7.925,
      visitedAt: now,
    );
    await engine.sync();
    server.editFromOtherDevice(plotKey, renamed(plot, 'Theirs').toPayload());
    await plots.deletePlot('id-1');
    await engine.sync();

    await resolver.keepTheirs((await resolver.pending()).single);

    expect((await localPlot()).name, 'Theirs');
    final visit = await db.select(db.visits).getSingle();
    expect(visit.deletedAt, isNull);
  });

  test('a delete on both sides is accepted without a conflict', () async {
    await createPlot();
    await engine.sync();
    server.deleteFromOtherDevice(plotKey);
    await plots.deletePlot('id-1');

    final report = await engine.sync();

    expect(report.conflicts, 0);
    expect(await db.select(db.plots).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('keeping a delete over a remote delete removes the record', () async {
    await createPlot();
    await engine.sync();
    await plots.deletePlot('id-1');
    final delete = (await store.operations()).single;
    await store.markConflict(
      delete,
      const RemoteRecord(record: plotKey, version: 3),
    );

    await resolver.keepMine((await resolver.pending()).single);

    expect(await db.select(db.plots).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
    expect(await resolver.pending(), isEmpty);
  });

  test('resolving an unknown conflict fails clearly', () async {
    await expectLater(resolver.keepMine('missing'), throwsStateError);
  });
}
