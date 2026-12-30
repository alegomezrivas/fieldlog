import 'package:drift/drift.dart';
import 'package:field_database/src/geo_point.dart';

// The names of these enum values are stored in the database: renaming one
// requires a migration.

enum VisitType { observation, irrigation, treatment, harvest }

enum EntityType { plot, visit, photo }

enum OperationKind { create, update, delete }

/// Life of an operation while it stays in the outbox.
///
/// There is no "synced" value: an accepted operation is deleted.
enum OutboxState { pending, sending, conflict, failed }

/// Columns shared by the records that are synced with the server.
mixin SyncedRecord on Table {
  /// UUID created on the phone, so records can be linked while offline.
  TextColumn get id => text()();

  /// Last version confirmed by the server, or 0 if it was never synced.
  IntColumn get version => integer().withDefault(const Constant(0))();

  DateTimeColumn get updatedAt => dateTime()();

  /// Set when the user deletes the record. The row is removed once the server
  /// confirms the deletion.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PlotRow')
class Plots extends Table with SyncedRecord {
  TextColumn get name => text()();
  TextColumn get crop => text()();
  TextColumn get boundary => text().map(const BoundaryConverter())();
  RealColumn get areaHa => real()();

  @override
  List<String> get customConstraints => ['CHECK (area_ha >= 0)'];
}

@DataClassName('VisitRow')
@TableIndex(name: 'visits_by_plot', columns: {#plotId, #visitedAt})
class Visits extends Table with SyncedRecord {
  // Deferred: remote changes can bring a visit before its plot, as long as
  // both arrive in the same transaction.
  TextColumn get plotId =>
      text().references(Plots, #id, initiallyDeferred: true)();
  TextColumn get type => textEnum<VisitType>()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  RealColumn get lat => real()();
  RealColumn get lng => real()();
  RealColumn get accuracyM => real().nullable()();
  DateTimeColumn get visitedAt => dateTime()();

  @override
  List<String> get customConstraints => [
    'CHECK (lat BETWEEN -90 AND 90)',
    'CHECK (lng BETWEEN -180 AND 180)',
  ];
}

@DataClassName('PhotoRow')
@TableIndex(name: 'photos_by_visit', columns: {#visitId})
class Photos extends Table {
  TextColumn get id => text()();
  TextColumn get visitId =>
      text().references(Visits, #id, initiallyDeferred: true)();

  /// File name inside the photos folder of the app. It is never an absolute
  /// path, because iOS can move that folder when the app is updated.
  TextColumn get localPath => text().nullable()();
  TextColumn get remoteUrl => text().nullable()();

  /// Last version confirmed by the server, or 0 if it was never synced.
  /// Added in schema version 2.
  IntColumn get version => integer().withDefault(const Constant(0))();

  /// When the photo was taken. Null only for rows from schema version 1.
  DateTimeColumn get takenAt => dateTime().nullable()();

  /// Set when the user deletes the photo, until the server confirms it.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (local_path IS NOT NULL OR remote_url IS NOT NULL)',
  ];
}

/// Local changes waiting for the server.
@DataClassName('OutboxEntry')
@TableIndex(name: 'outbox_by_entity', columns: {#entityType, #entityId, #seq})
@TableIndex(name: 'outbox_by_state', columns: {#state, #nextAttemptAt})
class Outbox extends Table {
  /// Sending order. Values are never reused, not even after a deletion.
  IntColumn get seq => integer().autoIncrement()();

  /// UUID that lets the server ignore an operation it already applied.
  TextColumn get opId => text().unique()();
  TextColumn get entityType => textEnum<EntityType>()();
  TextColumn get entityId => text()();
  TextColumn get kind => textEnum<OperationKind>()();

  /// JSON body of the record as it has to be sent.
  TextColumn get payload => text()();

  /// Version the change was made on, which the server uses to find conflicts.
  IntColumn get baseVersion => integer()();
  TextColumn get state =>
      textEnum<OutboxState>().withDefault(Constant(OutboxState.pending.name))();

  /// Times the operation may have reached the server. It is increased before
  /// each request, so 0 guarantees that the server has never seen it.
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Server copy of a record whose operation was rejected with a conflict.
@DataClassName('ConflictRow')
class Conflicts extends Table {
  TextColumn get opId =>
      text().references(Outbox, #opId, onDelete: KeyAction.cascade)();
  TextColumn get entityId => text()();
  TextColumn get remotePayload => text()();
  IntColumn get remoteVersion => integer()();
  DateTimeColumn get detectedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {opId};
}

/// Progress of the download of remote changes. It has a single row.
/// The newest server copy of a record that changed on the server while it
/// had local changes. It is applied once the local changes are gone, so no
/// remote change is lost after the sync cursor has moved past it.
@DataClassName('DeferredChangeRow')
class DeferredChanges extends Table {
  TextColumn get entityType => textEnum<EntityType>()();
  TextColumn get entityId => text()();
  IntColumn get version => integer()();

  /// JSON of the record, or null when the server deleted it.
  TextColumn get payload => text().nullable()();

  @override
  Set<Column> get primaryKey => {entityType, entityId};
}

@DataClassName('SyncStateRow')
class SyncState extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get cursor => text().nullable()();
  DateTimeColumn get lastSuccessAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (id = 1)'];
}
