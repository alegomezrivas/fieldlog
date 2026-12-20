import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository repository;

  final now = DateTime.utc(2026, 12, 20, 10);
  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];

  setUp(() {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    repository = LocalPlotRepository(
      database: db,
      clock: () => now,
      newId: () => 'id-${++next}',
    );
  });

  tearDown(() => db.close());

  // createPlot takes id-1 for the plot and id-2 for its operation.
  Future<Plot> createPlot([String name = 'North field']) => repository
      .createPlot(name: name, crop: 'Orange', boundary: boundary, areaHa: 4.2);

  Future<List<OutboxEntry>> outbox() =>
      (db.select(db.outbox)..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();

  /// Simulates the sync engine, which is not written yet.
  Future<void> setOperation(String opId, {OutboxState? state, int? attempts}) =>
      (db.update(db.outbox)..where((o) => o.opId.equals(opId))).write(
        OutboxCompanion(
          state: state == null ? const Value.absent() : Value(state),
          attempts: attempts == null ? const Value.absent() : Value(attempts),
        ),
      );

  /// Simulates a server that accepted every operation of the plot.
  Future<void> confirmOnServer(String plotId, {int version = 1}) async {
    await (db.delete(db.outbox)..where((o) => o.entityId.equals(plotId))).go();
    await (db.update(db.plots)..where((p) => p.id.equals(plotId))).write(
      PlotsCompanion(version: Value(version)),
    );
  }

  Future<void> addVisit(String id, {int version = 0}) => db
      .into(db.visits)
      .insert(
        VisitsCompanion.insert(
          id: id,
          plotId: 'id-1',
          type: VisitType.observation,
          lat: 37.03,
          lng: -7.93,
          visitedAt: now,
          updatedAt: now,
          version: Value(version),
        ),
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

  String payloadName(OutboxEntry entry) =>
      (jsonDecode(entry.payload) as Map<String, Object?>)['name']! as String;

  group('updatePlot', () {
    test('saves the new data in the plot', () async {
      final plot = await createPlot();

      await repository.updatePlot(renamed(plot, 'South field'));

      final row = await db.select(db.plots).getSingle();
      expect(row.name, 'South field');
    });

    test('keeps one operation after two offline edits', () async {
      final plot = await createPlot();

      await repository.updatePlot(renamed(plot, 'Second name'));
      await repository.updatePlot(renamed(plot, 'Third name'));

      final entries = await outbox();
      expect(entries, hasLength(1));
      expect(entries.single.kind, OperationKind.create);
      expect(payloadName(entries.single), 'Third name');
    });

    test('adds an update to a plot without pending operations', () async {
      final plot = await createPlot();
      await confirmOnServer('id-1', version: 3);

      await repository.updatePlot(renamed(plot, 'South field'));

      final entry = (await outbox()).single;
      expect(entry.kind, OperationKind.update);
      expect(entry.baseVersion, 3);
      expect(payloadName(entry), 'South field');
    });

    test('adds a second operation while the first one is sent', () async {
      final plot = await createPlot();
      await setOperation('id-2', state: OutboxState.sending, attempts: 1);

      await repository.updatePlot(renamed(plot, 'South field'));

      final entries = await outbox();
      expect(entries.map((e) => e.kind), [
        OperationKind.create,
        OperationKind.update,
      ]);
      expect(payloadName(entries.first), 'North field');
      expect(entries.first.state, OutboxState.sending);
    });

    test('adds a second operation after a lost answer', () async {
      final plot = await createPlot();
      await setOperation('id-2', attempts: 1);

      await repository.updatePlot(renamed(plot, 'South field'));

      final entries = await outbox();
      expect(entries, hasLength(2));
      expect(payloadName(entries.first), 'North field');
      expect(payloadName(entries.last), 'South field');
    });

    test('updates a conflict without resolving it', () async {
      final plot = await createPlot();
      await setOperation('id-2', state: OutboxState.conflict, attempts: 1);

      await repository.updatePlot(renamed(plot, 'South field'));

      final entry = (await outbox()).single;
      expect(entry.state, OutboxState.conflict);
      expect(payloadName(entry), 'South field');
    });

    test('sends a failed operation again with a new id', () async {
      final plot = await createPlot();
      await setOperation('id-2', state: OutboxState.failed, attempts: 2);

      await repository.updatePlot(renamed(plot, 'South field'));

      final entry = (await outbox()).single;
      expect(entry.opId, isNot('id-2'));
      expect(entry.state, OutboxState.pending);
      expect(entry.attempts, 0);
      expect(payloadName(entry), 'South field');
    });

    test('rejects a deleted plot', () async {
      final plot = await createPlot();
      await confirmOnServer('id-1');
      await repository.deletePlot('id-1');

      await expectLater(
        repository.updatePlot(renamed(plot, 'South field')),
        throwsStateError,
      );
    });
  });

  group('deletePlot', () {
    test('leaves no trace of a plot that was never sent', () async {
      await createPlot();
      await addVisit('visit-1');

      await repository.deletePlot('id-1');

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await db.select(db.visits).get(), isEmpty);
      expect(await outbox(), isEmpty);
    });

    test('queues one delete for a synced plot', () async {
      await createPlot();
      await confirmOnServer('id-1', version: 2);

      await repository.deletePlot('id-1');

      final row = await db.select(db.plots).getSingle();
      expect(row.deletedAt, now);
      final entry = (await outbox()).single;
      expect(entry.kind, OperationKind.delete);
      expect(entry.baseVersion, 2);
    });

    test('removes unsent visits and keeps the synced ones', () async {
      await createPlot();
      await confirmOnServer('id-1');
      await addVisit('synced-visit', version: 1);
      await addVisit('new-visit');

      await repository.deletePlot('id-1');

      final visits = await db.select(db.visits).get();
      expect(visits.map((v) => v.id), ['synced-visit']);
      expect(visits.single.deletedAt, now);
      final entries = await outbox();
      expect(entries.map((e) => e.kind), [OperationKind.delete]);
    });

    test('turns an unsent update into the deletion', () async {
      final plot = await createPlot();
      await confirmOnServer('id-1');
      await repository.updatePlot(renamed(plot, 'South field'));

      await repository.deletePlot('id-1');

      final entry = (await outbox()).single;
      expect(entry.kind, OperationKind.delete);
      expect(jsonDecode(entry.payload), {'id': 'id-1'});
    });

    test('adds a delete after a possibly applied operation', () async {
      await createPlot();
      await setOperation('id-2', attempts: 1);

      await repository.deletePlot('id-1');

      final entries = await outbox();
      expect(entries.map((e) => e.kind), [
        OperationKind.create,
        OperationKind.delete,
      ]);
      expect((await db.select(db.plots).getSingle()).deletedAt, now);
    });

    test('is rejected while the plot has a conflict', () async {
      await createPlot();
      await setOperation('id-2', state: OutboxState.conflict, attempts: 1);

      await expectLater(repository.deletePlot('id-1'), throwsStateError);
      expect((await db.select(db.plots).getSingle()).deletedAt, isNull);
    });

    test('does nothing for a plot that does not exist', () async {
      await repository.deletePlot('missing');

      expect(await outbox(), isEmpty);
    });
  });

  group('watchPlots', () {
    test('hides deleted plots and sorts by name', () async {
      await createPlot('beta');
      await createPlot('Alpha');
      await createPlot('Gamma');
      await confirmOnServer('id-5');
      await repository.deletePlot('id-5');

      final plots = await repository.watchPlots().first;

      expect(plots.map((p) => p.name), ['Alpha', 'beta']);
    });

    test('derives the status from the outbox', () async {
      await createPlot('a');
      await createPlot('b');
      await createPlot('c');
      await createPlot('d');
      await confirmOnServer('id-1');
      await setOperation('id-4', state: OutboxState.sending, attempts: 1);
      await setOperation('id-6', state: OutboxState.conflict, attempts: 1);
      await setOperation('id-8', state: OutboxState.failed, attempts: 1);

      final plots = await repository.watchPlots().first;

      expect(plots.map((p) => p.syncStatus), [
        SyncStatus.synced,
        SyncStatus.pending,
        SyncStatus.conflict,
        SyncStatus.failed,
      ]);
    });

    test('emits again when only the outbox changes', () async {
      await createPlot();
      final statuses = <List<SyncStatus>>[];
      final subscription = repository.watchPlots().listen(
        (plots) => statuses.add([for (final plot in plots) plot.syncStatus]),
      );
      await pumpEventQueue();

      await db.delete(db.outbox).go();
      await pumpEventQueue();
      await subscription.cancel();

      expect(statuses, [
        [SyncStatus.pending],
        [SyncStatus.synced],
      ]);
    });
  });
}
