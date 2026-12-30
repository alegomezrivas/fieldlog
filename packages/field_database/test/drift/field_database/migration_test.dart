import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:field_database/src/field_database.dart';
import 'package:test/test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  group('every migration', () {
    // Each step must produce exactly the schema of the target version.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = FieldDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('from 1 to 2 keeps the data and adds the photo columns', () async {
    const updatedAt = '2026-12-29T10:00:00.000Z';
    const plot = v1.PlotsData(
      id: 'p1',
      version: 3,
      updatedAt: updatedAt,
      name: 'North field',
      crop: 'Citrus',
      boundary: '[[-7.93,37.03],[-7.92,37.03],[-7.92,37.04]]',
      areaHa: 4.2,
    );
    const visit = v1.VisitsData(
      id: 'v1',
      version: 1,
      updatedAt: updatedAt,
      plotId: 'p1',
      type: 'harvest',
      notes: 'Ripe',
      lat: 37.035,
      lng: -7.925,
      visitedAt: updatedAt,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: FieldDatabase.new,
      createItems: (batch, oldDb) => batch
        ..insert(oldDb.plots, plot)
        ..insert(oldDb.visits, visit)
        ..insert(
          oldDb.photos,
          const v1.PhotosData(id: 'ph1', visitId: 'v1', localPath: 'ph1.jpg'),
        ),
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.plots).get(), hasLength(1));
        expect(await newDb.select(newDb.visits).get(), hasLength(1));
        expect(await newDb.select(newDb.photos).get(), [
          const v2.PhotosData(
            id: 'ph1',
            visitId: 'v1',
            localPath: 'ph1.jpg',
            version: 0,
          ),
        ]);
      },
    );
  });
}
