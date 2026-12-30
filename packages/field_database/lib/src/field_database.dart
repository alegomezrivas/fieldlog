import 'package:drift/drift.dart';
import 'package:field_database/src/field_database.steps.dart';
import 'package:field_database/src/geo_point.dart';
import 'package:field_database/src/tables.dart';

part 'field_database.g.dart';

/// Local storage of the app.
///
/// It only stores data. The rules that keep a record and its outbox operation
/// together belong to `field_repository`.
@DriftDatabase(
  tables: [
    Plots,
    Visits,
    Photos,
    Outbox,
    Conflicts,
    DeferredChanges,
    SyncState,
  ],
)
class FieldDatabase extends _$FieldDatabase {
  new(super.e);

  /// After changing a table, increase this number, run
  /// `dart run drift_dev make-migrations` and write the migration step.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        // Photos get a version and a soft delete, like plots and visits.
        await m.addColumn(schema.photos, schema.photos.version);
        await m.addColumn(schema.photos, schema.photos.takenAt);
        await m.addColumn(schema.photos, schema.photos.deletedAt);
      },
    ),
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless every connection enables them.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
