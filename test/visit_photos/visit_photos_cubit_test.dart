import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/visit_photos/cubit/visit_photos_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPhotoRepository repository;
  late MockPhotoSource source;
  late PhotoFiles files;
  late StreamController<List<Photo>> photos;

  final now = DateTime.utc(2026, 12, 29, 10);
  final photo = Photo(
    id: 'ph1',
    visitId: 'v1',
    localPath: 'photo-1.jpg',
    remoteUrl: null,
    takenAt: now,
    version: 0,
    syncStatus: SyncStatus.pending,
  );

  setUpAll(() => registerFallbackValue(PhotoOrigin.camera));

  setUp(() {
    repository = MockPhotoRepository();
    source = MockPhotoSource();
    files = tempPhotoFiles();
    photos = StreamController.broadcast();
    when(() => repository.watchPhotos('v1')).thenAnswer((_) => photos.stream);
    when(
      () => repository.addPhoto(
        visitId: any(named: 'visitId'),
        fileName: any(named: 'fileName'),
        takenAt: any(named: 'takenAt'),
      ),
    ).thenAnswer((_) async => photo);
    when(() => repository.deletePhoto(any())).thenAnswer((_) async {});
    when(() => source.pick(any())).thenAnswer((_) async => [1, 2, 3]);
  });

  tearDown(() => photos.close());

  VisitPhotosCubit build({String? visitId}) => VisitPhotosCubit(
    repository: repository,
    files: files,
    source: source,
    visitId: visitId,
    clock: () => now,
  );

  group('VisitPhotosCubit', () {
    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'shows the photos of a saved visit',
      build: () => build(visitId: 'v1'),
      act: (_) => photos.add([photo]),
      expect: () => [
        VisitPhotosState(photos: [photo]),
      ],
    );

    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'adds a photo to a saved visit right away',
      build: () => build(visitId: 'v1'),
      act: (cubit) => cubit.add(PhotoOrigin.gallery),
      expect: () => [
        const VisitPhotosState(busy: true),
        const VisitPhotosState(),
      ],
      verify: (_) {
        verify(() => source.pick(PhotoOrigin.gallery)).called(1);
        verify(
          () => repository.addPhoto(
            visitId: 'v1',
            fileName: 'photo-1.jpg',
            takenAt: now,
          ),
        ).called(1);
      },
    );

    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'keeps the photos of a new visit until it is saved',
      build: build,
      act: (cubit) async {
        await cubit.add(PhotoOrigin.camera);
        await cubit.add(PhotoOrigin.camera);
        cubit.unstage('photo-1.jpg');
        await cubit.attachTo('v9');
        await cubit.attachTo('v10');
      },
      skip: 4,
      expect: () => [
        const VisitPhotosState(staged: ['photo-2.jpg']),
        const VisitPhotosState(),
      ],
      verify: (_) => verify(
        () => repository.addPhoto(
          visitId: 'v9',
          fileName: 'photo-2.jpg',
          takenAt: now,
        ),
      ).called(1),
    );

    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'does nothing when the user cancels',
      setUp: () => when(() => source.pick(any())).thenAnswer((_) async => null),
      build: build,
      act: (cubit) => cubit.add(PhotoOrigin.camera),
      expect: () => [
        const VisitPhotosState(busy: true),
        const VisitPhotosState(),
      ],
    );

    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'says when the camera fails',
      setUp: () =>
          when(() => source.pick(any())).thenThrow(Exception('no camera')),
      build: build,
      act: (cubit) => cubit.add(PhotoOrigin.camera),
      expect: () => [
        const VisitPhotosState(busy: true),
        const VisitPhotosState(failed: true),
        const VisitPhotosState(),
      ],
      errors: () => [isA<Exception>()],
    );

    blocTest<VisitPhotosCubit, VisitPhotosState>(
      'deletes a photo, unless it is in conflict',
      setUp: () =>
          when(() => repository.deletePhoto('blocked'))
              .thenThrow(StateError('conflict')),
      build: () => build(visitId: 'v1'),
      act: (cubit) async {
        await cubit.delete('ph1');
        await cubit.delete('blocked');
      },
      expect: () => [
        const VisitPhotosState(failed: true),
        const VisitPhotosState(),
      ],
      verify: (_) => verify(() => repository.deletePhoto('ph1')).called(1),
    );
  });
}
