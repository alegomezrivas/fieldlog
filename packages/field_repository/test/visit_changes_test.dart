import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository plots;
  late LocalVisitRepository visits;

  final now = DateTime.utc(2026, 12, 20, 10);
  final morning = DateTime.utc(2026, 12, 20, 8);
  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];

  setUp(() async {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    String newId() => 'id-${++next}';
    plots = LocalPlotRepository(database: db, clock: () => now, newId: newId);
    visits = LocalVisitRepository(database: db, clock: () => now, newId: newId);

    // The plot takes id-1 and its operation id-2. It is already synced.
    await plots.createPlot(
      name: 'North field',
      crop: 'Orange',
      boundary: boundary,
      areaHa: 4.2,
    );
    await confirmOnServer(db, 'id-1');
  });

  tearDown(() => db.close());

  // Each visit takes the next id, and its operation the one after it.
  Future<Visit> createVisit({DateTime? visitedAt, String notes = ''}) =>
      visits.createVisit(
        plotId: 'id-1',
        type: VisitType.irrigation,
        lat: 37.035,
        lng: -7.925,
        accuracyM: 4,
        visitedAt: visitedAt ?? morning,
        notes: notes,
      );

  Future<List<OutboxEntry>> outbox() =>
      (db.select(db.outbox)..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();

  Future<void> setOperation(String opId, {OutboxState? state, int? attempts}) =>
      (db.update(db.outbox)..where((o) => o.opId.equals(opId))).write(
        OutboxCompanion(
          state: state == null ? const Value.absent() : Value(state),
          attempts: attempts == null ? const Value.absent() : Value(attempts),
        ),
      );

  Visit withNotes(Visit visit, String notes) => Visit(
    id: visit.id,
    plotId: visit.plotId,
    type: visit.type,
    notes: notes,
    lat: visit.lat,
    lng: visit.lng,
    accuracyM: visit.accuracyM,
    visitedAt: visit.visitedAt,
    version: visit.version,
    updatedAt: visit.updatedAt,
    syncStatus: visit.syncStatus,
  );

  Map<String, Object?> payloadOf(OutboxEntry entry) =>
      jsonDecode(entry.payload) as Map<String, Object?>;

  group('createVisit', () {
    test('stores the visit and queues its creation', () async {
      final visit = await createVisit(notes: ' Drip line checked ');

      expect(visit.id, 'id-3');
      expect(visit.notes, 'Drip line checked');
      expect(visit.syncStatus, SyncStatus.pending);
      final entry = (await outbox()).single;
      expect(entry.entityType, EntityType.visit);
      expect(entry.kind, OperationKind.create);
      expect(payloadOf(entry), {
        'id': 'id-3',
        'plotId': 'id-1',
        'type': 'irrigation',
        'notes': 'Drip line checked',
        'lat': 37.035,
        'lng': -7.925,
        'accuracyM': 4.0,
        'visitedAt': '2026-12-20T08:00:00.000Z',
        'updatedAt': '2026-12-20T10:00:00.000Z',
      });
    });

    test('is rejected for a deleted plot', () async {
      await plots.deletePlot('id-1');

      await expectLater(createVisit(), throwsStateError);
      expect(await db.select(db.visits).get(), isEmpty);
    });

    test('is rejected for a plot that does not exist', () async {
      await expectLater(
        visits.createVisit(
          plotId: 'missing',
          type: VisitType.harvest,
          lat: 37,
          lng: -7.9,
          visitedAt: morning,
        ),
        throwsStateError,
      );
    });

    test('rejects a position that does not exist', () async {
      await expectLater(
        visits.createVisit(
          plotId: 'id-1',
          type: VisitType.harvest,
          lat: 91,
          lng: -7.9,
          visitedAt: morning,
        ),
        throwsArgumentError,
      );
      expect(await outbox(), isEmpty);
    });
  });

  group('updateVisit', () {
    test('keeps one operation after two offline edits', () async {
      final visit = await createVisit();

      await visits.updateVisit(withNotes(visit, 'First'));
      await visits.updateVisit(withNotes(visit, 'Second'));

      final entry = (await outbox()).single;
      expect(entry.kind, OperationKind.create);
      expect(payloadOf(entry)['notes'], 'Second');
    });

    test('adds a second operation after a lost answer', () async {
      final visit = await createVisit();
      await setOperation('id-4', attempts: 1);

      await visits.updateVisit(withNotes(visit, 'Second'));

      final entries = await outbox();
      expect(entries.map((e) => e.kind), [
        OperationKind.create,
        OperationKind.update,
      ]);
      expect(payloadOf(entries.first)['notes'], '');
    });

    test('rejects a deleted visit', () async {
      final visit = await createVisit();
      await confirmOnServer(db, 'id-3', table: db.visits);
      await visits.deleteVisit('id-3');

      await expectLater(
        visits.updateVisit(withNotes(visit, 'Second')),
        throwsStateError,
      );
    });
  });

  group('deleteVisit', () {
    test('leaves no trace of a visit that was never sent', () async {
      await createVisit();
      await db
          .into(db.photos)
          .insert(
            PhotosCompanion.insert(
              id: 'photo-1',
              visitId: 'id-3',
              localPath: const Value('photo-1.jpg'),
            ),
          );

      await visits.deleteVisit('id-3');

      expect(await db.select(db.visits).get(), isEmpty);
      expect(await db.select(db.photos).get(), isEmpty);
      expect(await outbox(), isEmpty);
    });

    test('queues one delete for a synced visit', () async {
      await createVisit();
      await confirmOnServer(db, 'id-3', table: db.visits, version: 2);

      await visits.deleteVisit('id-3');

      expect((await db.select(db.visits).getSingle()).deletedAt, now);
      final entry = (await outbox()).single;
      expect(entry.kind, OperationKind.delete);
      expect(entry.baseVersion, 2);
    });

    test('is rejected while the visit has a conflict', () async {
      await createVisit();
      await setOperation('id-4', state: OutboxState.conflict, attempts: 1);

      await expectLater(visits.deleteVisit('id-3'), throwsStateError);
    });
  });

  group('watchVisits', () {
    test('shows the visits of one plot, newest first', () async {
      await createVisit(visitedAt: morning);
      await createVisit(visitedAt: morning.add(const Duration(hours: 1)));
      await createVisit(visitedAt: morning.subtract(const Duration(days: 1)));
      await confirmOnServer(db, 'id-7', table: db.visits);
      await visits.deleteVisit('id-7');

      final shown = await visits.watchVisits('id-1').first;

      expect(shown.map((v) => v.id), ['id-5', 'id-3']);
      expect(await visits.watchVisits('other-plot').first, isEmpty);
    });

    test('emits again when only the outbox changes', () async {
      await createVisit();
      final statuses = <List<SyncStatus>>[];
      final subscription = visits
          .watchVisits('id-1')
          .listen(
            (shown) => statuses.add([for (final v in shown) v.syncStatus]),
          );
      await pumpEventQueue();

      await setOperation('id-4', state: OutboxState.failed, attempts: 1);
      await pumpEventQueue();
      await subscription.cancel();

      expect(statuses, [
        [SyncStatus.pending],
        [SyncStatus.failed],
      ]);
    });
  });
}

/// Simulates a server that accepted every operation of a record.
Future<void> confirmOnServer(
  FieldDatabase db,
  String id, {
  TableInfo<Table, Object?>? table,
  int version = 1,
}) async {
  await (db.delete(db.outbox)..where((o) => o.entityId.equals(id))).go();
  final target = table ?? db.plots;
  await db.customUpdate(
    'UPDATE ${target.actualTableName} SET version = ? WHERE id = ?',
    variables: [Variable.withInt(version), Variable.withString(id)],
    updates: {target},
  );
}
