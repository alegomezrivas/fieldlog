import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:test/test.dart';

void main() {
  late FieldDatabase db;
  late LocalPlotRepository plots;
  late LocalVisitRepository visits;
  late LocalPhotoRepository photos;
  late DriftSyncStore store;

  final now = DateTime.utc(2026, 12, 29, 10);

  setUp(() async {
    db = FieldDatabase(NativeDatabase.memory());
    var next = 0;
    String newId() => 'id-${++next}';
    plots = LocalPlotRepository(database: db, clock: () => now, newId: newId);
    visits = LocalVisitRepository(database: db, clock: () => now, newId: newId);
    photos = LocalPhotoRepository(database: db, clock: () => now, newId: newId);
    store = DriftSyncStore(database: db, clock: () => now);

    // Plot id-1 (operation id-2) and visit id-3 (operation id-4).
    await plots.createPlot(
      name: 'North field',
      crop: 'Citrus',
      boundary: const [
        GeoPoint(lng: -7.93, lat: 37.03),
        GeoPoint(lng: -7.92, lat: 37.03),
        GeoPoint(lng: -7.92, lat: 37.04),
      ],
      areaHa: 4.2,
    );
    await visits.createVisit(
      plotId: 'id-1',
      type: VisitType.observation,
      lat: 37.035,
      lng: -7.925,
      visitedAt: now,
    );
  });

  tearDown(() => db.close());

  Future<Photo> addPhoto([String fileName = 'a.jpg']) =>
      photos.addPhoto(visitId: 'id-3', fileName: fileName, takenAt: now);

  Future<void> acceptAll() async {
    for (final operation in await store.operations()) {
      final sending = await store.markSending(operation);
      await store.markAccepted(sending!, version: 1);
    }
  }

  group('addPhoto', () {
    test('stores the photo and queues it after its visit', () async {
      final photo = await addPhoto();

      expect(photo.localPath, 'a.jpg');
      expect(photo.syncStatus, SyncStatus.pending);
      expect(await photos.watchPhotos('id-3').first, [photo]);

      final operation = (await store.operations()).last;
      expect(operation.record, RecordKey('photo', photo.id));
      expect(operation.parent, const RecordKey('visit', 'id-3'));
      expect(operation.payload['visitId'], 'id-3');
    });

    test('refuses a visit that does not exist', () async {
      await expectLater(
        photos.addPhoto(visitId: 'gone', fileName: 'a.jpg', takenAt: now),
        throwsStateError,
      );
    });
  });

  group('deletePhoto', () {
    test('removes a photo the server never saw', () async {
      final photo = await addPhoto();

      await photos.deletePhoto(photo.id);

      expect(await photos.watchPhotos('id-3').first, isEmpty);
      expect(await db.select(db.photos).get(), isEmpty);
      expect((await store.operations()).map((o) => o.record.type), [
        'plot',
        'visit',
      ]);
    });

    test('hides a synced photo and queues its deletion', () async {
      final photo = await addPhoto();
      await acceptAll();

      await photos.deletePhoto(photo.id);
      await photos.deletePhoto(photo.id);

      expect(await photos.watchPhotos('id-3').first, isEmpty);
      final operation = (await store.operations()).single;
      expect(operation.kind, ChangeKind.delete);
      expect(operation.baseVersion, 1);
    });

    test('waits while the photo is in conflict', () async {
      final photo = await addPhoto();
      final operation = (await store.operations()).last;
      await store.markConflict(
        operation,
        RemoteRecord(record: operation.record, version: 0),
      );

      await expectLater(photos.deletePhoto(photo.id), throwsStateError);
    });
  });

  test('keeps track of the files in use', () async {
    final photo = await addPhoto();
    await photos.setLocalFile(photo.id, 'b.jpg');

    expect(await photos.fileNamesInUse(), {'b.jpg'});
  });

  group('sync of the file', () {
    test('reads the image of a new photo once', () async {
      store = DriftSyncStore(
        database: db,
        clock: () => now,
        readPhoto: (name) async => name == 'a.jpg' ? [1, 2] : null,
      );
      await addPhoto();
      final operation = (await store.operations()).last;

      expect(await store.attachmentOf(operation), [1, 2]);
      expect(
        await store.attachmentOf((await store.operations()).first),
        isNull,
      );

      final uploaded = await store.markUploaded(operation, 'fake://a');

      expect(uploaded.payload['remoteUrl'], 'fake://a');
      expect(await store.attachmentOf(uploaded), isNull);
      expect((await store.operations()).last.payload['remoteUrl'], 'fake://a');
      expect(
        (await photos.watchPhotos('id-3').first).single.remoteUrl,
        'fake://a',
      );
    });

    test('has nothing to upload without a local file', () async {
      final photo = await addPhoto();
      await (db.update(db.photos)..where((p) => p.id.equals(photo.id))).write(
        const PhotosCompanion(remoteUrl: Value('fake://x')),
      );
      await db.customStatement(
        "UPDATE photos SET local_path = NULL WHERE id = '${photo.id}'",
      );

      expect(await store.attachmentOf((await store.operations()).last), isNull);
    });
  });

  group('photos from the server', () {
    test('are stored without a file and removed when deleted', () async {
      await acceptAll();
      const key = RecordKey('photo', 'remote-1');

      await store.applyRemote([
        const RemoteRecord(
          record: key,
          version: 1,
          payload: {
            'id': 'remote-1',
            'visitId': 'id-3',
            'remoteUrl': 'fake://r',
            'takenAt': '2026-12-28T10:00:00.000Z',
          },
        ),
        const RemoteRecord(
          record: RecordKey('photo', 'orphan'),
          version: 1,
          payload: {'id': 'orphan', 'visitId': 'gone', 'remoteUrl': 'x'},
        ),
      ], cursor: '1');

      final stored = (await photos.watchPhotos('id-3').first).single;
      expect(stored.id, 'remote-1');
      expect(stored.localPath, isNull);
      expect(stored.remoteUrl, 'fake://r');
      expect(stored.syncStatus, SyncStatus.synced);

      await store.applyRemote([
        const RemoteRecord(record: key, version: 2),
      ], cursor: '2');
      expect(await db.select(db.photos).get(), isEmpty);
    });

    test('go away with their visit', () async {
      await addPhoto();
      await acceptAll();

      await store.applyRemote([
        const RemoteRecord(record: RecordKey('visit', 'id-3'), version: 2),
      ], cursor: '1');

      expect(await db.select(db.photos).get(), isEmpty);
    });
  });
}
