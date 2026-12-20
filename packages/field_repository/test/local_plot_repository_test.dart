import 'dart:convert';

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
    final ids = ['plot-1', 'op-1', 'plot-2', 'op-2'].iterator;
    repository = LocalPlotRepository(
      database: db,
      clock: () => now,
      newId: () => (ids..moveNext()).current,
    );
  });

  tearDown(() => db.close());

  Future<Plot> createNorthField() => repository.createPlot(
    name: ' North field ',
    crop: 'Orange',
    boundary: boundary,
    areaHa: 4.2,
  );

  group('LocalPlotRepository.createPlot', () {
    test('returns the new plot as pending', () async {
      final plot = await createNorthField();

      expect(
        plot,
        Plot(
          id: 'plot-1',
          name: 'North field',
          crop: 'Orange',
          boundary: boundary,
          areaHa: 4.2,
          version: 0,
          updatedAt: now,
          syncStatus: SyncStatus.pending,
        ),
      );
    });

    test('stores the plot as never synced', () async {
      await createNorthField();

      final row = await db.select(db.plots).getSingle();
      expect(row.id, 'plot-1');
      expect(row.name, 'North field');
      expect(row.boundary, boundary);
      expect(row.version, 0);
      expect(row.updatedAt, now);
    });

    test('queues one create operation that was never attempted', () async {
      await createNorthField();

      final entry = await db.select(db.outbox).getSingle();
      expect(entry.opId, 'op-1');
      expect(entry.entityType, EntityType.plot);
      expect(entry.entityId, 'plot-1');
      expect(entry.kind, OperationKind.create);
      expect(entry.baseVersion, 0);
      expect(entry.state, OutboxState.pending);
      expect(entry.attempts, 0);
      expect(jsonDecode(entry.payload), {
        'id': 'plot-1',
        'name': 'North field',
        'crop': 'Orange',
        'boundary': [
          [-7.93, 37.03],
          [-7.92, 37.03],
          [-7.92, 37.04],
        ],
        'areaHa': 4.2,
        'updatedAt': '2026-12-20T10:00:00.000Z',
      });
    });

    test('stores nothing when the operation cannot be written', () async {
      // An existing operation takes the id the next operation will get, so
      // the outbox insert fails after the plot insert succeeded.
      await db
          .into(db.outbox)
          .insert(
            OutboxCompanion.insert(
              opId: 'op-1',
              entityType: EntityType.plot,
              entityId: 'other-plot',
              kind: OperationKind.create,
              payload: '{}',
              baseVersion: 0,
              createdAt: now,
            ),
          );

      await expectLater(createNorthField(), throwsException);

      expect(await db.select(db.plots).get(), isEmpty);
      final outbox = await db.select(db.outbox).get();
      expect(outbox.map((entry) => entry.entityId), ['other-plot']);
    });

    test('rejects invalid data without writing anything', () async {
      await expectLater(
        repository.createPlot(
          name: '  ',
          crop: 'Orange',
          boundary: boundary,
          areaHa: 4.2,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.createPlot(
          name: 'North field',
          crop: 'Orange',
          boundary: boundary.take(2).toList(),
          areaHa: 4.2,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.createPlot(
          name: 'North field',
          crop: 'Orange',
          boundary: boundary,
          areaHa: -1,
        ),
        throwsArgumentError,
      );

      expect(await db.select(db.plots).get(), isEmpty);
      expect(await db.select(db.outbox).get(), isEmpty);
    });

    test('stores dates in UTC whatever the clock returns', () async {
      final local = DateTime(2026, 12, 20, 11);
      final ids = ['plot-1', 'op-1'].iterator;
      final plot =
          await LocalPlotRepository(
            database: db,
            clock: () => local,
            newId: () => (ids..moveNext()).current,
          ).createPlot(
            name: 'North field',
            crop: 'Orange',
            boundary: boundary,
            areaHa: 4.2,
          );

      expect(plot.updatedAt.isUtc, isTrue);
      expect(plot.updatedAt, local.toUtc());
    });
  });
}
