import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:sync_engine/sync_engine.dart';

/// Writes and removes local records on behalf of the server, together with
/// their photos and pending operations. Callers run it inside a transaction.
final class LocalRecords {
  new(this._database);

  final FieldDatabase _database;

  /// Local version of a record, or null if it is not stored here.
  Future<int?> versionOf(RecordKey key) async => switch (_typeOf(key)) {
    EntityType.plot => (await (_database.select(
      _database.plots,
    )..where((p) => p.id.equals(key.id))).getSingleOrNull())?.version,
    EntityType.visit => (await (_database.select(
      _database.visits,
    )..where((v) => v.id.equals(key.id))).getSingleOrNull())?.version,
    EntityType.photo => (await (_database.select(
      _database.photos,
    )..where((p) => p.id.equals(key.id))).getSingleOrNull())?.version,
  };

  Future<void> setVersion(RecordKey key, int version) async {
    switch (_typeOf(key)) {
      case EntityType.plot:
        await (_database.update(_database.plots)
              ..where((p) => p.id.equals(key.id)))
            .write(PlotsCompanion(version: Value(version)));
      case EntityType.visit:
        await (_database.update(_database.visits)
              ..where((v) => v.id.equals(key.id)))
            .write(VisitsCompanion(version: Value(version)));
      case EntityType.photo:
        await (_database.update(_database.photos)
              ..where((p) => p.id.equals(key.id)))
            .write(PhotosCompanion(version: Value(version)));
    }
  }

  /// Stores the server copy of a record, or removes the record if the server
  /// deleted it.
  Future<void> write(RemoteRecord remote) async {
    final payload = remote.payload;
    if (payload == null) {
      await remove(remote.record);
      return;
    }

    switch (_typeOf(remote.record)) {
      case EntityType.plot:
        await _database
            .into(_database.plots)
            .insertOnConflictUpdate(
              PlotsCompanion.insert(
                id: remote.record.id,
                name: payload['name']! as String,
                crop: payload['crop']! as String,
                boundary: [
                  for (final point
                      in (payload['boundary']! as List<Object?>)
                          .cast<List<Object?>>())
                    GeoPoint(
                      lng: (point[0]! as num).toDouble(),
                      lat: (point[1]! as num).toDouble(),
                    ),
                ],
                areaHa: (payload['areaHa']! as num).toDouble(),
                updatedAt: DateTime.parse(payload['updatedAt']! as String),
                version: Value(remote.version),
                deletedAt: const Value(null),
              ),
            );
        await _restoreVisitsOf(remote.record.id);
      case EntityType.visit:
        await _database
            .into(_database.visits)
            .insertOnConflictUpdate(
              VisitsCompanion.insert(
                id: remote.record.id,
                plotId: payload['plotId']! as String,
                type: VisitType.values.byName(payload['type']! as String),
                notes: Value(payload['notes']! as String),
                lat: (payload['lat']! as num).toDouble(),
                lng: (payload['lng']! as num).toDouble(),
                accuracyM: Value((payload['accuracyM'] as num?)?.toDouble()),
                visitedAt: DateTime.parse(payload['visitedAt']! as String),
                updatedAt: DateTime.parse(payload['updatedAt']! as String),
                version: Value(remote.version),
                deletedAt: const Value(null),
              ),
            );
      case EntityType.photo:
        final visitId = payload['visitId']! as String;
        // The visit was removed here and the server will remove the photo
        // too: there is nothing to attach it to.
        if (await versionOf(RecordKey('visit', visitId)) == null) return;
        final takenAt = payload['takenAt'] as String?;
        // The local file, if any, is kept: only the server fields change.
        await _database
            .into(_database.photos)
            .insertOnConflictUpdate(
              PhotosCompanion.insert(
                id: remote.record.id,
                visitId: visitId,
                remoteUrl: Value(payload['remoteUrl'] as String?),
                takenAt: Value(
                  takenAt == null ? null : DateTime.parse(takenAt),
                ),
                version: Value(remote.version),
                deletedAt: const Value(null),
              ),
            );
    }
  }

  /// Removes a record, everything that depends on it and their operations.
  Future<void> remove(RecordKey key) async {
    switch (_typeOf(key)) {
      case EntityType.plot:
        await removePlot(key.id);
      case EntityType.visit:
        await removeVisit(key.id);
      case EntityType.photo:
        await removePhoto(key.id);
    }
  }

  /// Brings back a record whose local delete was dropped.
  Future<void> undelete(RecordKey key) async {
    switch (_typeOf(key)) {
      case EntityType.plot:
        await (_database.update(_database.plots)
              ..where((p) => p.id.equals(key.id)))
            .write(const PlotsCompanion(deletedAt: Value(null)));
        await _restoreVisitsOf(key.id);
      case EntityType.visit:
        await (_database.update(_database.visits)
              ..where((v) => v.id.equals(key.id)))
            .write(const VisitsCompanion(deletedAt: Value(null)));
      case EntityType.photo:
        await (_database.update(_database.photos)
              ..where((p) => p.id.equals(key.id)))
            .write(const PhotosCompanion(deletedAt: Value(null)));
    }
  }

  Future<void> removePhoto(String photoId) async {
    await removeOperations(EntityType.photo, [photoId]);
    await (_database.delete(
      _database.photos,
    )..where((p) => p.id.equals(photoId))).go();
  }

  Future<void> removePlot(String plotId) async {
    final visits = await (_database.select(
      _database.visits,
    )..where((v) => v.plotId.equals(plotId))).get();
    for (final visit in visits) {
      await removeVisit(visit.id);
    }
    await removeOperations(EntityType.plot, [plotId]);
    await (_database.delete(
      _database.plots,
    )..where((p) => p.id.equals(plotId))).go();
  }

  Future<void> removeVisit(String visitId) async {
    final photos = await (_database.select(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).get();

    await removeOperations(EntityType.photo, [
      for (final photo in photos) photo.id,
    ]);
    await removeOperations(EntityType.visit, [visitId]);
    await (_database.delete(
      _database.photos,
    )..where((p) => p.visitId.equals(visitId))).go();
    await (_database.delete(
      _database.visits,
    )..where((v) => v.id.equals(visitId))).go();
  }

  Future<void> removeOperations(EntityType type, List<String> ids) async {
    if (ids.isEmpty) return;
    await (_database.delete(_database.outbox)
          ..where((o) => o.entityType.equalsValue(type) & o.entityId.isIn(ids)))
        .go();
  }

  Future<bool> hasOperations(RecordKey key) async {
    final count = _database.outbox.seq.count();
    final query = _database.selectOnly(_database.outbox)
      ..addColumns([count])
      ..where(
        _database.outbox.entityType.equalsValue(_typeOf(key)) &
            _database.outbox.entityId.equals(key.id),
      );
    return (await query.getSingle()).read(count)! > 0;
  }

  /// Keeps a server change that arrived while the record had local changes,
  /// unless a newer one is already kept.
  Future<void> defer(RemoteRecord remote) async {
    final kept = await _deferredOf(remote.record);
    if (kept != null && kept.version >= remote.version) return;

    final payload = remote.payload;
    await _database
        .into(_database.deferredChanges)
        .insertOnConflictUpdate(
          DeferredChangesCompanion.insert(
            entityType: _typeOf(remote.record),
            entityId: remote.record.id,
            version: remote.version,
            payload: Value(payload == null ? null : jsonEncode(payload)),
          ),
        );
  }

  /// Applies the server change kept by [defer] once the record has no local
  /// changes left, unless the local copy, or the [confirmedVersion] the
  /// server just gave it, is at least as new.
  Future<void> settle(RecordKey key, {int confirmedVersion = 0}) async {
    if (await hasOperations(key)) return;
    final kept = await _deferredOf(key);
    if (kept == null) return;

    await (_database.delete(_database.deferredChanges)..where(
          (d) =>
              d.entityType.equalsValue(_typeOf(key)) &
              d.entityId.equals(key.id),
        ))
        .go();
    final local = await versionOf(key) ?? 0;
    if (kept.version <= max(local, confirmedVersion)) return;

    final json = kept.payload;
    final payload = json == null
        ? null
        : jsonDecode(json) as Map<String, Object?>;
    // A visit needs its plot. Without it the server change is out of date.
    if (payload != null &&
        _typeOf(key) == EntityType.visit &&
        await versionOf(RecordKey('plot', payload['plotId']! as String)) ==
            null) {
      return;
    }
    // A photo checks its visit in [write].
    await write(
      RemoteRecord(record: key, version: kept.version, payload: payload),
    );
  }

  /// A local plot delete hides its visits without an operation of their own,
  /// because the server deletes them with the plot. When the plot comes back
  /// from the server, those visits come back with it.
  Future<void> _restoreVisitsOf(String plotId) async {
    final hidden = await (_database.select(
      _database.visits,
    )..where((v) => v.plotId.equals(plotId) & v.deletedAt.isNotNull())).get();
    for (final visit in hidden) {
      if (await hasOperations(RecordKey('visit', visit.id))) continue;
      await (_database.update(_database.visits)
            ..where((v) => v.id.equals(visit.id)))
          .write(const VisitsCompanion(deletedAt: Value(null)));
    }
  }

  Future<DeferredChangeRow?> _deferredOf(RecordKey key) =>
      (_database.select(_database.deferredChanges)..where(
            (d) =>
                d.entityType.equalsValue(_typeOf(key)) &
                d.entityId.equals(key.id),
          ))
          .getSingleOrNull();

  static EntityType _typeOf(RecordKey key) =>
      EntityType.values.byName(key.type);
}
