import 'dart:async';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/plot_detail/view/plot_detail_page.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:fieldlog/visit_form/view/visit_form_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository plots;
  late MockVisitRepository visits;
  late MockLocationService location;
  late FakeMapRenderer renderer;
  late StreamController<List<Plot>> plotStream;

  final plot = buildPlot(syncStatus: SyncStatus.pending);
  final visit = buildVisit(notes: 'Leaves look dry');

  setUp(() {
    plots = MockPlotRepository();
    visits = MockVisitRepository();
    location = MockLocationService();
    renderer = FakeMapRenderer();
    plotStream = StreamController.broadcast();
    when(plots.watchPlots).thenAnswer((_) => plotStream.stream);
    when(() => visits.watchVisits('p1'))
        .thenAnswer((_) => Stream.value([visit]));
    when(() => plots.deletePlot('p1')).thenAnswer((_) async {});
    when(location.current).thenAnswer((_) async => const LocationDenied());
  });

  tearDown(() => plotStream.close());

  Future<void> open(WidgetTester tester) async {
    await tester.pumpApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              Navigator.of(context).push(PlotDetailPage.route('p1')),
          child: const Text('open'),
        ),
      ),
      plots: plots,
      visits: visits,
      location: location,
      renderer: renderer,
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    plotStream.add([plot]);
    await tester.pumpAndSettle();
  }

  group('PlotDetailPage', () {
    testWidgets('shows the plot, its map and its visits', (tester) async {
      await open(tester);

      expect(find.text('North field'), findsOneWidget);
      expect(find.text('Citrus · 6.25 ha'), findsOneWidget);
      expect(find.text('Waiting to be sent'), findsOneWidget);
      expect(find.text('Visits (1)'), findsOneWidget);
      expect(find.text('Irrigation'), findsOneWidget);
      expect(find.textContaining('Leaves look dry'), findsOneWidget);
      expect(renderer.config.plots, [MapPlot.of(plot)]);
    });

    testWidgets('says when there are no visits', (tester) async {
      when(() => visits.watchVisits('p1')).thenAnswer((_) => Stream.value([]));
      await open(tester);

      expect(find.text('Visits (0)'), findsOneWidget);
      expect(find.text('No visits yet.'), findsOneWidget);
    });

    testWidgets('opens the forms', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Edit plot'));
      await tester.pumpAndSettle();
      expect(find.byType(PlotFormPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('New visit'));
      await tester.pumpAndSettle();
      expect(find.byType(VisitFormPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Irrigation'));
      await tester.pumpAndSettle();
      expect(find.text('Edit visit'), findsOneWidget);
    });

    testWidgets('deletes the plot after confirmation', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete North field?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => plots.deletePlot(any()));

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      verify(() => plots.deletePlot('p1')).called(1);

      // The repository then stops listing the plot, and the screen closes.
      plotStream.add([]);
      await tester.pumpAndSettle();
      expect(find.byType(PlotDetailPage), findsNothing);
    });

    testWidgets('explains why a plot in conflict is not deleted', (
      tester,
    ) async {
      when(() => plots.deletePlot('p1')).thenThrow(StateError('conflict'));
      await open(tester);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pump();

      expect(
        find.text('Resolve the conflict of this plot before deleting it.'),
        findsOneWidget,
      );
    });

    testWidgets('says the plot is gone when the user comes back', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Edit plot'));
      await tester.pumpAndSettle();

      plotStream.add([]);
      await tester.pumpAndSettle();
      expect(find.byType(PlotFormPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('This plot no longer exists.'), findsOneWidget);
    });
  });
}
