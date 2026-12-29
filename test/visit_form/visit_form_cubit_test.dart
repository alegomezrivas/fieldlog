import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/visit_form/cubit/visit_form_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockVisitRepository repository;
  late MockLocationService location;

  final now = DateTime.utc(2026, 12, 29, 10);
  final plot = buildPlot();
  final existing = buildVisit();
  const inside = GeoPoint(lng: -7.935, lat: 37.045);
  const outside = GeoPoint(lng: -7.9, lat: 37.1);

  setUpAll(() {
    registerFallbackValue(buildVisit());
    registerFallbackValue(VisitType.observation);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    repository = MockVisitRepository();
    location = MockLocationService();
    when(
      () => repository.createVisit(
        plotId: any(named: 'plotId'),
        type: any(named: 'type'),
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
        visitedAt: any(named: 'visitedAt'),
        notes: any(named: 'notes'),
        accuracyM: any(named: 'accuracyM'),
      ),
    ).thenAnswer((_) async => existing);
    when(() => repository.updateVisit(any())).thenAnswer((_) async {});
    when(() => repository.deleteVisit(any())).thenAnswer((_) async {});
  });

  VisitFormCubit build({Visit? initial}) => VisitFormCubit(
    repository: repository,
    location: location,
    plot: plot,
    initial: initial,
    clock: () => now,
  );

  group('VisitFormCubit', () {
    test('starts now, without a position, for a new visit', () {
      final cubit = build();

      expect(cubit.state, VisitFormState(visitedAt: now));
      expect(cubit.isEditing, isFalse);
      expect(cubit.isOutsidePlot, isFalse);
    });

    test('starts with the data of the visit it edits', () {
      final cubit = build(initial: existing);

      expect(cubit.isEditing, isTrue);
      expect(cubit.state.type, existing.type);
      expect(
        cubit.state.position,
        GeoPoint(lng: existing.lng, lat: existing.lat),
      );
      expect(cubit.state.accuracyM, existing.accuracyM);
    });

    blocTest<VisitFormCubit, VisitFormState>(
      'takes the GPS position',
      setUp: () =>
          when(location.current)
              .thenAnswer((_) async => const LocationFound(inside, 4.5)),
      build: build,
      act: (cubit) => cubit.locate(),
      expect: () => [
        VisitFormState(visitedAt: now, location: LocationStatus.locating),
        VisitFormState(
          visitedAt: now,
          position: inside,
          accuracyM: 4.5,
          location: LocationStatus.gps,
        ),
      ],
    );

    for (final (result, status) in [
      (const LocationDenied(), LocationStatus.denied),
      (const LocationServiceOff(), LocationStatus.off),
      (const LocationUnavailable(), LocationStatus.unavailable),
    ]) {
      blocTest<VisitFormCubit, VisitFormState>(
        'says why there is no position: ${status.name}',
        setUp: () => when(location.current).thenAnswer((_) async => result),
        build: build,
        act: (cubit) => cubit.locate(),
        skip: 1,
        expect: () => [VisitFormState(visitedAt: now, location: status)],
      );
    }

    blocTest<VisitFormCubit, VisitFormState>(
      'replaces the GPS position with a tap, without accuracy',
      build: () => build(initial: existing),
      act: (cubit) => cubit.pointPicked(outside),
      verify: (cubit) {
        expect(cubit.state.position, outside);
        expect(cubit.state.accuracyM, isNull);
        expect(cubit.state.location, LocationStatus.manual);
        expect(cubit.isOutsidePlot, isTrue);
      },
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'asks for a position before saving',
      build: build,
      act: (cubit) => cubit.save(),
      expect: () => [VisitFormState(visitedAt: now, showErrors: true)],
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'records a new visit',
      build: build,
      act: (cubit) async {
        cubit
          ..typeChanged(VisitType.harvest)
          ..notesChanged(' Ripe ')
          ..dateChanged(DateTime.utc(2026, 12, 28))
          ..pointPicked(inside);
        await cubit.save();
      },
      skip: 4,
      expect: () => [
        isA<VisitFormState>().having(
          (s) => s.status,
          'status',
          VisitFormStatus.saving,
        ),
        isA<VisitFormState>().having(
          (s) => s.status,
          'status',
          VisitFormStatus.saved,
        ),
      ],
      verify: (_) => verify(
        () => repository.createVisit(
          plotId: 'p1',
          type: VisitType.harvest,
          lat: inside.lat,
          lng: inside.lng,
          visitedAt: DateTime.utc(2026, 12, 28),
          notes: 'Ripe',
        ),
      ).called(1),
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'saves the changes of the visit it edits',
      build: () => build(initial: existing),
      act: (cubit) {
        cubit.notesChanged('Updated');
        return cubit.save();
      },
      verify: (_) {
        final saved =
            verify(() => repository.updateVisit(captureAny())).captured.single
                as Visit;
        expect(saved.id, existing.id);
        expect(saved.notes, 'Updated');
        expect(saved.accuracyM, existing.accuracyM);
      },
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'reports a visit the repository refuses',
      setUp: () =>
          when(() => repository.updateVisit(any()))
              .thenThrow(ArgumentError('lat')),
      build: () => build(initial: existing),
      act: (cubit) => cubit.save(),
      skip: 1,
      expect: () => [
        isA<VisitFormState>().having(
          (s) => s.status,
          'status',
          VisitFormStatus.failure,
        ),
      ],
      errors: () => [isA<ArgumentError>()],
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'deletes the visit it edits',
      build: () => build(initial: existing),
      act: (cubit) => cubit.delete(),
      expect: () => [
        isA<VisitFormState>().having(
          (s) => s.status,
          'status',
          VisitFormStatus.deleted,
        ),
      ],
      verify: (_) => verify(() => repository.deleteVisit('v1')).called(1),
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'says when a conflict blocks the delete',
      setUp: () =>
          when(() => repository.deleteVisit(any()))
              .thenThrow(StateError('conflict')),
      build: () => build(initial: existing),
      act: (cubit) => cubit.delete(),
      expect: () => [
        isA<VisitFormState>().having(
          (s) => s.status,
          'status',
          VisitFormStatus.deleteBlocked,
        ),
      ],
    );

    blocTest<VisitFormCubit, VisitFormState>(
      'has nothing to delete for a new visit',
      build: build,
      act: (cubit) => cubit.delete(),
      expect: () => <VisitFormState>[],
    );
  });
}
