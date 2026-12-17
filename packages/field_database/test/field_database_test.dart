import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;

  final now = DateTime.utc(2026, 12, 17, 9, 30);
  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];

  PlotsCompanion plot([String id = 'plot-1']) => PlotsCompanion.insert(
    id: id,
    name: 'North field',
    crop: 'Orange',
    boundary: boundary,
    areaHa: 4.2,
    updatedAt: now,
  );

  VisitsCompanion visit({String plotId = 'plot-1', double lat = 37.03}) =>
      VisitsCompanion.insert(
        id: 'visit-1',
        plotId: plotId,
        type: VisitType.irrigation,
        lat: lat,
        lng: -7.93,
        visitedAt: now,
        updatedAt: now,
      );

  OutboxCompanion operation(String opId) => OutboxCompanion.insert(
    opId: opId,
    entityType: EntityType.plot,
    entityId: 'plot-1',
    kind: OperationKind.create,
    payload: '{}',
    baseVersion: 0,
    createdAt: now,
  );

  setUp(() => db = FieldDatabase(NativeDatabase.memory()));

  tearDown(() => db.close());

  group('plots', () {
    test('keep their boundary, dates in UTC and an initial version', () async {
      await db.into(db.plots).insert(plot());

      final row = await db.select(db.plots).getSingle();

      expect(row.boundary, boundary);
      expect(row.updatedAt, now);
      expect(row.updatedAt.isUtc, isTrue);
      expect(row.version, 0);
      expect(row.deletedAt, isNull);
    });
  });

  group('visits', () {
    test('need an existing plot', () async {
      await expectLater(
        db.into(db.visits).insert(visit(plotId: 'missing')),
        throwsException,
      );
    });

    test('can be stored before their plot in one transaction', () async {
      await db.transaction(() async {
        await db.into(db.visits).insert(visit());
        await db.into(db.plots).insert(plot());
      });

      expect(await db.select(db.visits).get(), hasLength(1));
    });

    test('reject positions that do not exist', () async {
      await db.into(db.plots).insert(plot());

      await expectLater(
        db.into(db.visits).insert(visit(lat: 91)),
        throwsException,
      );
    });
  });

  group('outbox', () {
    test('starts operations as pending and never attempted', () async {
      await db.into(db.outbox).insert(operation('op-1'));

      final entry = await db.select(db.outbox).getSingle();

      expect(entry.state, OutboxState.pending);
      expect(entry.attempts, 0);
      expect(entry.nextAttemptAt, isNull);
    });

    test('rejects a repeated operation id', () async {
      await db.into(db.outbox).insert(operation('op-1'));

      await expectLater(
        db.into(db.outbox).insert(operation('op-1')),
        throwsException,
      );
    });

    test('never reuses a sequence number', () async {
      final first = await db.into(db.outbox).insert(operation('op-1'));
      await db.delete(db.outbox).go();

      final second = await db.into(db.outbox).insert(operation('op-2'));

      expect(second, greaterThan(first));
    });

    test('is rolled back together with its record', () async {
      await expectLater(
        db.transaction(() async {
          await db.into(db.plots).insert(plot());
          await db.into(db.outbox).insert(operation('op-1'));
          throw StateError('the app was interrupted');
        }),
        throwsStateError,
      );

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await db.select(db.outbox).get(), isEmpty);
    });
  });

  group('conflicts', () {
    test('disappear with their operation', () async {
      await db.into(db.outbox).insert(operation('op-1'));
      await db
          .into(db.conflicts)
          .insert(
            ConflictsCompanion.insert(
              opId: 'op-1',
              entityId: 'plot-1',
              remotePayload: '{}',
              remoteVersion: 3,
              detectedAt: now,
            ),
          );

      await db.delete(db.outbox).go();

      expect(await db.select(db.conflicts).get(), isEmpty);
    });
  });

  group('sync state', () {
    test('has a single row', () async {
      await db.into(db.syncState).insert(const SyncStateCompanion());

      await expectLater(
        db
            .into(db.syncState)
            .insert(const SyncStateCompanion(id: Value(2))),
        throwsException,
      );
    });
  });
}
