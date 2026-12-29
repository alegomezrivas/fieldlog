import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/plot_detail/view/plot_detail_page.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:fieldlog/plots/view/plots_page.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository plots;
  late MockVisitRepository visits;
  late FakeMapRenderer renderer;
  late MockSyncBloc sync;

  final north = buildPlot();
  final south = buildPlot(
    id: 'p2',
    name: 'South field',
    crop: 'Olive',
    areaHa: 2.5,
    syncStatus: SyncStatus.pending,
  );

  setUp(() {
    plots = MockPlotRepository();
    visits = MockVisitRepository();
    renderer = FakeMapRenderer();
    sync = MockSyncBloc();
    when(() => sync.state).thenReturn(const SyncState());
    when(sync.syncNow).thenAnswer((_) async {});
    when(plots.watchPlots)
        .thenAnswer((_) => Stream.value([north, south]).asBroadcastStream());
    when(() => visits.watchVisits(any())).thenAnswer((_) => Stream.value([]));
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpApp(
      const PlotsPage(),
      plots: plots,
      visits: visits,
      renderer: renderer,
      syncBloc: sync,
    );
    await tester.pump();
  }

  group('PlotsPage', () {
    testWidgets('draws every plot on the map', (tester) async {
      await pump(tester);

      expect(renderer.config.plots, [MapPlot.of(north), MapPlot.of(south)]);
      expect(renderer.config.center, faroCenter);
    });

    testWidgets('opens a plot tapped on the map', (tester) async {
      await pump(tester);

      renderer.config.onPlotTap!('p2');
      await tester.pumpAndSettle();

      expect(find.byType(PlotDetailPage), findsOneWidget);
    });

    testWidgets('lists the plots with their crop and area', (tester) async {
      await pump(tester);

      await tester.tap(find.byTooltip('Show as list'));
      await tester.pump();

      expect(find.text('North field'), findsOneWidget);
      expect(find.text('Olive · 2.5 ha'), findsOneWidget);
      expect(find.byTooltip('Waiting to be sent'), findsOneWidget);

      await tester.tap(find.text('South field'));
      await tester.pumpAndSettle();
      expect(find.byType(PlotDetailPage), findsOneWidget);
    });

    testWidgets('syncs when the list is pulled down', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Show as list'));
      await tester.pump();

      await tester.fling(find.text('North field'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      verify(sync.syncNow).called(1);
    });

    testWidgets('says when there are no plots', (tester) async {
      when(plots.watchPlots).thenAnswer((_) => Stream.value([]));
      await pump(tester);

      await tester.tap(find.byTooltip('Show as list'));
      await tester.pump();

      expect(find.textContaining('No plots yet'), findsOneWidget);
    });

    testWidgets('offers a retry when the plots cannot be read', (tester) async {
      when(plots.watchPlots).thenAnswer((_) => Stream.error(StateError('x')));
      await pump(tester);

      expect(find.text('The plots could not be loaded.'), findsOneWidget);
      when(plots.watchPlots).thenAnswer((_) => Stream.value([north]));
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();

      expect(renderer.config.plots, [MapPlot.of(north)]);
    });

    testWidgets('opens the form for a new plot', (tester) async {
      await pump(tester);

      await tester.tap(find.text('New plot'));
      await tester.pumpAndSettle();

      expect(find.byType(PlotFormPage), findsOneWidget);
    });
  });
}
