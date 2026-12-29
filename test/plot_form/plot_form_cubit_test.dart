import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/plot_form/cubit/plot_form_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository repository;
  final existing = buildPlot();

  setUpAll(() => registerFallbackValue(buildPlot()));

  setUp(() {
    repository = MockPlotRepository();
    when(
      () => repository.createPlot(
        name: any(named: 'name'),
        crop: any(named: 'crop'),
        boundary: any(named: 'boundary'),
        areaHa: any(named: 'areaHa'),
      ),
    ).thenAnswer((_) async => existing);
    when(() => repository.updatePlot(any())).thenAnswer((_) async {});
  });

  PlotFormCubit build({Plot? initial}) =>
      PlotFormCubit(repository: repository, initial: initial);

  group('PlotFormCubit', () {
    test('starts empty for a new plot', () {
      final cubit = build();

      expect(cubit.state, const PlotFormState());
      expect(cubit.isEditing, isFalse);
      expect(cubit.state.areaHa, 0);
    });

    test('starts with the data of the plot it edits', () {
      final cubit = build(initial: existing);

      expect(cubit.isEditing, isTrue);
      expect(cubit.state.name, existing.name);
      expect(cubit.state.boundary, existing.boundary);
      expect(cubit.state.areaHa, closeTo(6.5, 1.5));
    });

    blocTest<PlotFormCubit, PlotFormState>(
      'adds, removes and clears corners',
      build: build,
      act: (cubit) => cubit
        ..pointAdded(faroBoundary[0])
        ..pointAdded(faroBoundary[1])
        ..lastPointRemoved()
        ..pointsCleared()
        ..lastPointRemoved(),
      expect: () => [
        PlotFormState(boundary: [faroBoundary[0]]),
        PlotFormState(boundary: [faroBoundary[0], faroBoundary[1]]),
        PlotFormState(boundary: [faroBoundary[0]]),
        const PlotFormState(),
      ],
    );

    blocTest<PlotFormCubit, PlotFormState>(
      'shows what is missing instead of saving',
      build: build,
      act: (cubit) {
        cubit.nameChanged('  ');
        return cubit.save();
      },
      expect: () => [
        const PlotFormState(name: '  '),
        const PlotFormState(name: '  ', showErrors: true),
      ],
      verify: (_) => verifyNever(
        () => repository.createPlot(
          name: any(named: 'name'),
          crop: any(named: 'crop'),
          boundary: any(named: 'boundary'),
          areaHa: any(named: 'areaHa'),
        ),
      ),
    );

    blocTest<PlotFormCubit, PlotFormState>(
      'creates a plot with its measured area',
      build: build,
      act: (cubit) async {
        cubit
          ..nameChanged(' New field ')
          ..cropChanged(' Fig ');
        faroBoundary.forEach(cubit.pointAdded);
        await cubit.save();
      },
      skip: 6,
      expect: () => [
        isA<PlotFormState>().having(
          (s) => s.status,
          'status',
          PlotFormStatus.saving,
        ),
        isA<PlotFormState>().having(
          (s) => s.status,
          'status',
          PlotFormStatus.saved,
        ),
      ],
      verify: (_) {
        final area =
            verify(
                  () => repository.createPlot(
                    name: 'New field',
                    crop: 'Fig',
                    boundary: faroBoundary,
                    areaHa: captureAny(named: 'areaHa'),
                  ),
                ).captured.single
                as double;
        expect(area, closeTo(6.5, 1.5));
      },
    );

    blocTest<PlotFormCubit, PlotFormState>(
      'saves the changes of the plot it edits',
      build: () => build(initial: existing),
      act: (cubit) {
        cubit.nameChanged('Renamed');
        return cubit.save();
      },
      verify: (_) {
        final saved =
            verify(() => repository.updatePlot(captureAny())).captured.single
                as Plot;
        expect(saved.id, existing.id);
        expect(saved.name, 'Renamed');
        expect(saved.version, existing.version);
      },
    );

    blocTest<PlotFormCubit, PlotFormState>(
      'reports a plot the repository refuses',
      setUp: () =>
          when(() => repository.updatePlot(any()))
              .thenThrow(StateError('deleted')),
      build: () => build(initial: existing),
      act: (cubit) => cubit.save(),
      expect: () => [
        isA<PlotFormState>().having(
          (s) => s.status,
          'status',
          PlotFormStatus.saving,
        ),
        isA<PlotFormState>().having(
          (s) => s.status,
          'status',
          PlotFormStatus.failure,
        ),
      ],
      errors: () => [isA<StateError>()],
    );
  });
}
