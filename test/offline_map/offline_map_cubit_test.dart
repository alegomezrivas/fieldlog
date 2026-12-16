import 'package:bloc_test/bloc_test.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockInstaller extends Mock implements OfflineMapInstaller {}

void main() {
  late OfflineMapInstaller installer;

  setUp(() => installer = _MockInstaller());

  group('OfflineMapCubit', () {
    test('starts loading', () {
      expect(
        OfflineMapCubit(installer: installer).state,
        const OfflineMapLoading(),
      );
    });

    blocTest<OfflineMapCubit, OfflineMapState>(
      'emits the style once the map is installed',
      setUp: () => when(installer.install).thenAnswer((_) async => '{}'),
      build: () => OfflineMapCubit(installer: installer),
      act: (cubit) => cubit.load(),
      expect: () => const [OfflineMapLoading(), OfflineMapReady('{}')],
    );

    blocTest<OfflineMapCubit, OfflineMapState>(
      'emits a failure and reports the error when the install fails',
      setUp: () => when(installer.install).thenThrow(StateError('disk full')),
      build: () => OfflineMapCubit(installer: installer),
      act: (cubit) => cubit.load(),
      expect: () => const [OfflineMapLoading(), OfflineMapFailure()],
      errors: () => [isStateError],
    );
  });
}
