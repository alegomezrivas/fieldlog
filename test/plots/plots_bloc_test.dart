import 'package:bloc_test/bloc_test.dart';
import 'package:fieldlog/plots/bloc/plots_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository repository;
  final plot = buildPlot();

  setUp(() => repository = MockPlotRepository());

  group('PlotsBloc', () {
    blocTest<PlotsBloc, PlotsState>(
      'shows the plots of the repository as they change',
      setUp: () => when(repository.watchPlots).thenAnswer(
        (_) => Stream.fromIterable([
          [],
          [plot],
        ]),
      ),
      build: () => PlotsBloc(repository: repository),
      act: (bloc) => bloc.add(const PlotsSubscriptionRequested()),
      expect: () => [
        const PlotsState(),
        const PlotsState(status: PlotsStatus.ready),
        PlotsState(status: PlotsStatus.ready, plots: [plot]),
      ],
    );

    blocTest<PlotsBloc, PlotsState>(
      'reports a failure of the database',
      setUp: () =>
          when(repository.watchPlots)
              .thenAnswer((_) => Stream.error(StateError('closed'))),
      build: () => PlotsBloc(repository: repository),
      act: (bloc) => bloc.add(const PlotsSubscriptionRequested()),
      expect: () => [
        const PlotsState(),
        const PlotsState(status: PlotsStatus.failure),
      ],
      errors: () => [isA<StateError>()],
    );
  });
}
