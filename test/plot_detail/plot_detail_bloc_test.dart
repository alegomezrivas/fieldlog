import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/plot_detail/bloc/plot_detail_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository plots;
  late MockVisitRepository visits;
  late StreamController<List<Plot>> plotStream;
  late StreamController<List<Visit>> visitStream;

  final plot = buildPlot();
  final other = buildPlot(id: 'p2', name: 'Other');
  final visit = buildVisit();

  setUp(() {
    plots = MockPlotRepository();
    visits = MockVisitRepository();
    plotStream = StreamController();
    visitStream = StreamController();
    when(plots.watchPlots).thenAnswer((_) => plotStream.stream);
    when(() => visits.watchVisits('p1')).thenAnswer((_) => visitStream.stream);
    when(() => plots.deletePlot('p1')).thenAnswer((_) async {});
  });

  PlotDetailBloc build() =>
      PlotDetailBloc(plotId: 'p1', plots: plots, visits: visits);

  group('PlotDetailBloc', () {
    blocTest<PlotDetailBloc, PlotDetailState>(
      'follows the plot and its visits',
      build: build,
      act: (bloc) async {
        bloc.add(const PlotDetailSubscriptionRequested());
        plotStream.add([other, plot]);
        await Future<void>.delayed(Duration.zero);
        visitStream.add([visit]);
        await Future<void>.delayed(Duration.zero);
        plotStream.add([other]);
      },
      expect: () => [
        PlotDetailState(status: PlotDetailStatus.ready, plot: plot),
        PlotDetailState(
          status: PlotDetailStatus.ready,
          plot: plot,
          visits: [visit],
        ),
        PlotDetailState(
          status: PlotDetailStatus.gone,
          plot: plot,
          visits: [visit],
        ),
      ],
    );

    blocTest<PlotDetailBloc, PlotDetailState>(
      'deletes the plot',
      build: build,
      act: (bloc) => bloc.add(const PlotDetailDeleteRequested()),
      expect: () => <PlotDetailState>[],
      verify: (_) => verify(() => plots.deletePlot('p1')).called(1),
    );

    blocTest<PlotDetailBloc, PlotDetailState>(
      'says when a conflict blocks the delete',
      setUp: () =>
          when(() => plots.deletePlot('p1')).thenThrow(StateError('conflict')),
      build: build,
      act: (bloc) => bloc.add(const PlotDetailDeleteRequested()),
      expect: () => [
        const PlotDetailState(deleteBlocked: true),
        const PlotDetailState(),
      ],
    );
  });
}
