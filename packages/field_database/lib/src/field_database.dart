import 'package:drift/drift.dart';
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
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless every connection enables them.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
