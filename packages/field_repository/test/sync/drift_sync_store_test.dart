import 'dart:convert';

import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository plots;
  late LocalVisitRepository visits;
  late DriftSyncStore store;

  final now = DateTime.utc(2026, 12, 29, 10);
  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];
  const plotKey = RecordKey('plot', 'id-1');

  setUp(() {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    String newId() => 'id-${++next}';
    plots = LocalPlotRepository(database: db, clock: () => now, newId: newId);
    visits = LocalVisitRepository(database: db, clock: () => now, newId: newId);
    store = DriftSyncStore(database: db, clock: () => now);
  });

  tearDown(() => db.close());

  // The plot takes id-1 and its operation id-2.
  Future<Plot> createPlot() => plots.createPlot(
    name: 'North field',
    crop: 'Orange',
    boundary: boundary,
    areaHa: 4.2,
  );

  Future<OutboxEntry?> entry(String opId) => (db.select(
    db.outbox,
  )..where((o) => o.opId.equals(opId))).getSingleOrNull();

  Map<String, Object?> plotPayload(String name) => {
    'id': 'id-1',
    'name': name,
    'crop': 'Orange',
    'boundary': [
      [-7.93, 37.03],
      [-7.92, 37.03],
      [-7.92, 37.04],
    ],
    'areaHa': 4.2,
    'updatedAt': '2026-12-29T09:00:00.000Z',
  };

  group('operations', () {
    test('turns outbox rows into operations, in order', () async {
      await createPlot();
      await visits.createVisit(
        plotId: 'id-1',
        type: VisitType.observation,
        lat: 37.035,
        lng: -7.925,
        visitedAt: now,
      );

      final operations = await store.operations();

      expect(operations.map((o) => o.record), [
        plotKey,
        const RecordKey('visit', 'id-3'),
      ]);
      expect(operations.first.kind, ChangeKind.create);
      expect(operations.first.payload['name'], 'North field');
      expect(operations.first.parent, isNull);
      expect(operations.last.parent, plotKey);
    });

    test('leaves photos out for now', () async {
      await db
          .into(db.outbox)
          .insert(
            OutboxCompanion.insert(
              opId: 'photo-op',
              entityType: EntityType.photo,
              entityId: 'photo-1',
              kind: OperationKind.create,
              payload: '{}',
              baseVersion: 0,
              createdAt: now,
            ),
          );

      expect(await store.operations(), isEmpty);
    });
  });

  group('markSending', () {
    test('counts the attempt and returns the latest payload', () async {
      final plot = await createPlot();
      final stale = (await store.operations()).single;
      await plots.updatePlot(
        Plot(
          id: plot.id,
          name: 'Renamed',
          crop: plot.crop,
          boundary: plot.boundary,
          areaHa: plot.areaHa,
          version: plot.version,
          updatedAt: plot.updatedAt,
          syncStatus: plot.syncStatus,
        ),
      );

      final sending = await store.markSending(stale);

      expect(sending!.attempts, 1);
      expect(sending.state, OperationState.sending);
      expect(sending.payload['name'], 'Renamed');
    });

    test('returns null for an operation that no longer exists', () async {
      await createPlot();
      final operation = (await store.operations()).single;
      await plots.deletePlot('id-1');

      expect(await store.markSending(operation), isNull);
    });
  });

  group('markAccepted', () {
    test('stores the version and rebases the next operations', () async {
      final plot = await createPlot();
      final create = (await store.operations()).single;
      await store.markSending(create);
      await plots.updatePlot(plot);

      await store.markAccepted(create, version: 1);

      expect((await db.select(db.plots).getSingle()).version, 1);
      final update = await db.select(db.outbox).getSingle();
      expect(update.kind, OperationKind.update);
      expect(update.baseVersion, 1);
    });

    test('removes a plot and its visits after an accepted delete', () async {
      await createPlot();
      await visits.createVisit(
        plotId: 'id-1',
        type: VisitType.harvest,
        lat: 37.035,
        lng: -7.925,
        visitedAt: now,
      );
      for (final operation in await store.operations()) {
        await store.markSending(operation);
        await store.markAccepted(operation, version: 1);
      }
      await plots.deletePlot('id-1');
      final delete = (await store.operations()).single;

      await store.markAccepted(delete, version: 2);

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await db.select(db.visits).get(), isEmpty);
      expect(await db.select(db.outbox).get(), isEmpty);
    });
  });

  group('failures', () {
    test('a retry goes back to pending with its time and reason', () async {
      await createPlot();
      final operation = (await store.markSending(
        (await store.operations()).single,
      ))!;
      final later = now.add(const Duration(seconds: 4));

      await store.markRetry(operation, nextAttemptAt: later, error: 'offline');

      final row = (await entry('id-2'))!;
      expect(row.state, OutboxState.pending);
      expect(row.attempts, 1);
      expect(row.nextAttemptAt, later);
      expect(row.lastError, 'offline');
    });

    test('a conflict keeps the server copy', () async {
      await createPlot();
      final operation = (await store.operations()).single;

      await store.markConflict(
        operation,
        RemoteRecord(
          record: plotKey,
          version: 3,
          payload: plotPayload('Theirs'),
        ),
      );

      expect((await entry('id-2'))!.state, OutboxState.conflict);
      final conflict = await db.select(db.conflicts).getSingle();
      expect(conflict.remoteVersion, 3);
      expect(
        (jsonDecode(conflict.remotePayload) as Map<String, Object?>)['name'],
        'Theirs',
      );
    });

    test('a rejection marks the operation as failed', () async {
      await createPlot();
      final operation = (await store.operations()).single;

      await store.markFailed(operation, error: 'name is required');

      final row = (await entry('id-2'))!;
      expect(row.state, OutboxState.failed);
      expect(row.lastError, 'name is required');
    });

    test('operations left as sending go back to pending', () async {
      await createPlot();
      await store.markSending((await store.operations()).single);

      await store.recoverInterrupted();

      final row = (await entry('id-2'))!;
      expect(row.state, OutboxState.pending);
      expect(row.attempts, 1);
    });
  });

  group('applyRemote', () {
    test('stores new records and the cursor together', () async {
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 2, payload: plotPayload('A')),
        const RemoteRecord(
          record: RecordKey('visit', 'v-1'),
          version: 1,
          payload: {
            'id': 'v-1',
            'plotId': 'id-1',
            'type': 'harvest',
            'notes': 'Ripe',
            'lat': 37.03,
            'lng': -7.93,
            'accuracyM': null,
            'visitedAt': '2026-12-29T08:00:00.000Z',
            'updatedAt': '2026-12-29T08:00:00.000Z',
          },
        ),
      ], cursor: '2');

      final plot = await db.select(db.plots).getSingle();
      expect(plot.name, 'A');
      expect(plot.version, 2);
      expect(plot.boundary, boundary);
      final visit = await db.select(db.visits).getSingle();
      expect(visit.type, VisitType.harvest);
      expect(visit.accuracyM, isNull);
      expect(await store.readCursor(), '2');
    });

    test('ignores versions it already has', () async {
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 2, payload: plotPayload('New')),
      ], cursor: '1');

      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 1, payload: plotPayload('Old')),
      ], cursor: '2');

      expect((await db.select(db.plots).getSingle()).name, 'New');
      expect(await store.readCursor(), '2');
    });

    test('does not touch records with local changes', () async {
      await createPlot();

      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 5, payload: plotPayload('B')),
      ], cursor: '1');

      expect((await db.select(db.plots).getSingle()).name, 'North field');
    });

    test('removes a record the server deleted', () async {
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 1, payload: plotPayload('A')),
      ], cursor: '1');

      await store.applyRemote([
        const RemoteRecord(record: plotKey, version: 2),
        const RemoteRecord(record: RecordKey('plot', 'never-seen'), version: 2),
      ], cursor: '2');

      expect(await db.select(db.plots).get(), isEmpty);
    });

    test('keeps nothing from a page that cannot be applied', () async {
      await expectLater(
        store.applyRemote([
          RemoteRecord(record: plotKey, version: 1, payload: plotPayload('A')),
          const RemoteRecord(
            record: RecordKey('visit', 'v-1'),
            version: 1,
            payload: {
              'id': 'v-1',
              'plotId': 'id-1',
              'type': 'harvest',
              'notes': '',
              'lat': 91,
              'lng': -7.93,
              'visitedAt': '2026-12-29T08:00:00.000Z',
              'updatedAt': '2026-12-29T08:00:00.000Z',
            },
          ),
        ], cursor: '2'),
        throwsException,
      );

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await store.readCursor(), isNull);
    });
  });

  group('server changes that arrive during local changes', () {
    Future<void> accept(int version) async {
      final operation = (await store.operations()).first;
      await store.markSending(operation);
      await store.markAccepted(operation, version: version);
    }

    test('are applied once the local change is accepted', () async {
      await createPlot();
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 3, payload: plotPayload('B')),
        RemoteRecord(record: plotKey, version: 2, payload: plotPayload('A')),
      ], cursor: '2');

      await accept(1);

      final plot = await db.select(db.plots).getSingle();
      expect(plot.name, 'B');
      expect(plot.version, 3);
      expect(await db.select(db.deferredChanges).get(), isEmpty);
    });

    test('are dropped when the accepted change is newer', () async {
      await createPlot();
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 1, payload: plotPayload('A')),
      ], cursor: '1');

      await accept(2);

      final plot = await db.select(db.plots).getSingle();
      expect(plot.name, 'North field');
      expect(plot.version, 2);
      expect(await db.select(db.deferredChanges).get(), isEmpty);
    });

    test('wait while other local changes remain', () async {
      final plot = await createPlot();
      await accept(1);
      await plots.updatePlot(plot);
      // Once sent, an update is not merged with the next one.
      final first = (await store.markSending(
        (await store.operations()).single,
      ))!;
      await plots.updatePlot(plot);
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 5, payload: plotPayload('A')),
      ], cursor: '1');

      await store.markAccepted(first, version: 2);

      expect((await db.select(db.plots).getSingle()).name, 'North field');
      expect(await db.select(db.deferredChanges).get(), hasLength(1));
    });

    test('can delete the record', () async {
      await createPlot();
      await store.applyRemote([
        const RemoteRecord(record: plotKey, version: 2),
      ], cursor: '1');

      await accept(1);

      expect(await db.select(db.plots).get(), isEmpty);
    });

    test('replace an older copy kept by a conflict', () async {
      await createPlot();
      final operation = (await store.operations()).single;
      await store.markConflict(
        operation,
        RemoteRecord(record: plotKey, version: 2, payload: plotPayload('A')),
      );
      await store.applyRemote([
        RemoteRecord(record: plotKey, version: 3, payload: plotPayload('B')),
      ], cursor: '1');

      await ConflictResolver(
        database: db,
        newId: () => 'new-op',
      ).keepTheirs(operation.opId);

      final plot = await db.select(db.plots).getSingle();
      expect(plot.name, 'B');
      expect(plot.version, 3);
    });

    test('of a visit whose plot is gone are dropped', () async {
      await createPlot();
      await visits.createVisit(
        plotId: 'id-1',
        type: VisitType.observation,
        lat: 37.035,
        lng: -7.925,
        visitedAt: now,
      );
      await store.applyRemote([
        const RemoteRecord(
          record: RecordKey('visit', 'id-3'),
          version: 2,
          payload: {
            'id': 'id-3',
            'plotId': 'gone',
            'type': 'observation',
            'notes': '',
            'lat': 37.03,
            'lng': -7.93,
            'visitedAt': '2026-12-29T08:00:00.000Z',
            'updatedAt': '2026-12-29T08:00:00.000Z',
          },
        ),
      ], cursor: '1');
      final visit = (await store.operations()).last;
      await store.markSending(visit);

      await store.markAccepted(visit, version: 1);

      final row = await db.select(db.visits).getSingle();
      expect(row.plotId, 'id-1');
      expect(row.version, 1);
      expect(await db.select(db.deferredChanges).get(), isEmpty);
    });
  });
}
