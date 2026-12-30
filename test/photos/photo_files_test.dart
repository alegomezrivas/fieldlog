import 'dart:io';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sync_engine/sync_engine.dart';

import '../helpers/helpers.dart';

void main() {
  late Directory directory;
  late PhotoFiles files;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('photo_files');
    var next = 0;
    files = PhotoFiles(
      directory: Directory('${directory.path}/photos'),
      newName: () => 'p${++next}',
    );
  });

  tearDown(() => directory.deleteSync(recursive: true));

  group('PhotoFiles', () {
    test('saves, reads and prunes images', () async {
      final first = await files.save([1, 2]);
      final second = await files.save([3]);

      expect(first, 'p1.jpg');
      expect(await files.read(first), [1, 2]);
      expect(await files.read('missing.jpg'), isNull);

      expect(await files.prune({second}), 1);
      expect(files.fileOf(first).existsSync(), isFalse);
      expect(files.fileOf(second).existsSync(), isTrue);
    });

    test('has nothing to prune before the first photo', () async {
      expect(await files.prune(const {}), 0);
    });
  });

  group('PhotoImages', () {
    late MockPhotoRepository repository;

    Photo photo({String? localPath, String? remoteUrl}) => Photo(
      id: 'ph1',
      visitId: 'v1',
      localPath: localPath,
      remoteUrl: remoteUrl,
      takenAt: null,
      version: 1,
      syncStatus: SyncStatus.synced,
    );

    setUp(() {
      repository = MockPhotoRepository();
      when(() => repository.setLocalFile(any(), any()))
          .thenAnswer((_) async {});
    });

    test('uses the local file when it is there', () async {
      final name = await files.save([1]);
      final images = PhotoImages(
        files: files,
        repository: repository,
        download: (_) => fail('must not download'),
      );

      final file = await images.fileOf(photo(localPath: name));

      expect(file!.path, files.fileOf(name).path);
    });

    test('downloads a photo from the server once', () async {
      final images = PhotoImages(
        files: files,
        repository: repository,
        download: (url) async => url == 'fake://a' ? [9] : [],
      );

      final file = await images.fileOf(photo(remoteUrl: 'fake://a'));

      expect(file!.readAsBytesSync(), [9]);
      verify(() => repository.setLocalFile('ph1', 'p1.jpg')).called(1);
    });

    test('gives up quietly without connection or file', () async {
      final offline = PhotoImages(
        files: files,
        repository: repository,
        download: (_) async => throw const SyncUnavailable('offline'),
      );
      final missing = PhotoImages(
        files: files,
        repository: repository,
        download: (url) async => throw StateError('No file at $url'),
      );

      expect(await offline.fileOf(photo(remoteUrl: 'fake://a')), isNull);
      expect(await missing.fileOf(photo(remoteUrl: 'fake://a')), isNull);
      expect(await offline.fileOf(photo(localPath: 'gone.jpg')), isNull);
    });
  });
}
