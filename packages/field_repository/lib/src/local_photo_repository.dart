import 'package:drift/drift.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/src/models/photo.dart';
import 'package:field_repository/src/models/sync_status.dart';
import 'package:field_repository/src/outbox_writer.dart';
import 'package:field_repository/src/photo_repository.dart';
import 'package:field_repository/src/sync/local_records.dart';

/// [PhotoRepository] that writes to the local database.
///
/// Photos never change once taken: there are creates and deletes only.
final class LocalPhotoRepository implements PhotoRepository {
  new({required this._database, required this._clock, required this._newId});

  final FieldDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;
  late final _outbox = OutboxWriter(_database, _newId);
  late final _records = LocalRecords(_database);

  @override
  Stream<List<Photo>> watchPhotos(String visitId) {
    final query = _database.customSelect(
      '''
      SELECT p.*, ${OutboxWriter.syncStatusSql(EntityType.photo, 'p')}
        AS sync_status
      FROM photos p
      WHERE p.visit_id = ? AND p.deleted_at IS NULL
      ORDER BY p.taken_at, p.id
      ''',
      variables: [Variable.withString(visitId)],
      readsFrom: {_database.photos, _database.outbox},
    );
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          _toPhoto(
            _database.photos.map(row.data),
            SyncStatus.values.byName(row.read<String>('sync_status')),
          ),
      ],
    );
  }

  @override
  Future<Photo> addPhoto({
    required String visitId,
    required String fileName,
    required DateTime takenAt,
  }) async {
    return await _database.transaction(() async {
      final visit = await (_database.select(
        _database.visits,
      )..where((v) => v.id.equals(visitId))).getSingleOrNull();
      if (visit == null || visit.deletedAt != null) {
        throw StateError('Visit $visitId does not exist or was deleted');
      }

      final photo = Photo(
        id: _newId(),
        visitId: visitId,
        localPath: fileName,
        remoteUrl: null,
        takenAt: takenAt.toUtc(),
        version: 0,
        syncStatus: SyncStatus.pending,
      );
      await _database
          .into(_database.photos)
          .insert(
            PhotosCompanion.insert(
              id: photo.id,
              visitId: visitId,
              localPath: Value(fileName),
              takenAt: Value(photo.takenAt),
            ),
          );
      await _outbox.queueCreate(
        type: EntityType.photo,
        entityId: photo.id,
        payload: photo.toPayload(),
        now: _clock().toUtc(),
      );
      return photo;
    });
  }

  @override
  Future<void> deletePhoto(String id) async {
    await _database.transaction(() async {
      final row = await _findPhoto(id);
      if (row == null || row.deletedAt != null) return;

      final operations = await _outbox.operationsOf(EntityType.photo, id);
      if (operations.any((o) => o.state == OutboxState.conflict)) {
        throw StateError(
          'Photo $id has a conflict that must be resolved first',
        );
      }
      if (OutboxWriter.neverReachedServer(row.version, operations)) {
        await _records.removePhoto(id);
        return;
      }

      final now = _clock().toUtc();
      await (_database.update(_database.photos)..where((p) => p.id.equals(id)))
          .write(PhotosCompanion(deletedAt: Value(now)));
      await _outbox.queueDelete(
        type: EntityType.photo,
        entityId: id,
        baseVersion: row.version,
        now: now,
      );
    });
  }

  @override
  Future<void> setLocalFile(String id, String fileName) async {
    await (_database.update(_database.photos)..where((p) => p.id.equals(id)))
        .write(PhotosCompanion(localPath: Value(fileName)));
  }

  @override
  Future<Set<String>> fileNamesInUse() async {
    final rows = await (_database.select(
      _database.photos,
    )..where((p) => p.localPath.isNotNull())).get();
    return {for (final row in rows) ?row.localPath};
  }

  Future<PhotoRow?> _findPhoto(String id) => (_database.select(
    _database.photos,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  static Photo _toPhoto(PhotoRow row, SyncStatus status) => Photo(
    id: row.id,
    visitId: row.visitId,
    localPath: row.localPath,
    remoteUrl: row.remoteUrl,
    takenAt: row.takenAt,
    version: row.version,
    syncStatus: status,
  );
}
