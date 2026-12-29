import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockPlotRepository repository;
  late FakeMapRenderer renderer;
  final existing = buildPlot();

  setUpAll(() => registerFallbackValue(buildPlot()));

  setUp(() {
    repository = MockPlotRepository();
    renderer = FakeMapRenderer();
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

  /// Opens the form from another screen, so saving can close it.
  Future<void> open(WidgetTester tester, {Plot? plot}) async {
    await tester.pumpApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(PlotFormPage.route(plot)),
          child: const Text('open'),
        ),
      ),
      plots: repository,
      renderer: renderer,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('PlotFormPage', () {
    testWidgets('draws the corners the user taps', (tester) async {
      await open(tester);
      expect(find.text('New plot'), findsOneWidget);

      for (final point in faroBoundary) {
        renderer.config.onTap!(point);
        await tester.pump();
      }

      expect(renderer.config.draft, faroBoundary);
      expect(find.textContaining('Area: 6'), findsOneWidget);

      await tester.tap(find.byTooltip('Undo last corner'));
      await tester.pump();
      expect(renderer.config.draft, faroBoundary.take(3));

      await tester.tap(find.byTooltip('Clear outline'));
      await tester.pump();
      expect(renderer.config.draft, isEmpty);
    });

    testWidgets('shows what is missing', (tester) async {
      await open(tester);

      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('Mark at least 3 corners on the map'), findsOneWidget);
    });

    testWidgets('saves a new plot and closes', (tester) async {
      await open(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Fig grove');
      await tester.enterText(find.byType(TextFormField).last, 'Fig');
      faroBoundary.forEach(renderer.config.onTap!);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(
        () => repository.createPlot(
          name: 'Fig grove',
          crop: 'Fig',
          boundary: faroBoundary,
          areaHa: any(named: 'areaHa'),
        ),
      ).called(1);
      expect(find.byType(PlotFormPage), findsNothing);
    });

    testWidgets('edits a plot around its outline', (tester) async {
      await open(tester, plot: existing);

      expect(find.text('Edit plot'), findsOneWidget);
      expect(find.text('North field'), findsOneWidget);
      expect(renderer.config.draft, existing.boundary);
      expect(renderer.config.center, centerOf(existing.boundary));
    });

    testWidgets('tells the user when saving fails', (tester) async {
      when(() => repository.updatePlot(any())).thenThrow(StateError('deleted'));
      await open(tester, plot: existing);

      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.text('The changes could not be saved.'), findsOneWidget);
      expect(find.byType(PlotFormPage), findsOneWidget);
    });
  });
}
