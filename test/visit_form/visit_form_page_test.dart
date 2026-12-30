import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/visit_form/view/visit_form_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockVisitRepository repository;
  late MockLocationService location;
  late FakeMapRenderer renderer;

  final plot = buildPlot();
  final existing = buildVisit(notes: 'Leaves look dry');
  const inside = GeoPoint(lng: -7.935, lat: 37.045);
  const outside = GeoPoint(lng: -7.9, lat: 37.1);

  setUpAll(() {
    registerFallbackValue(PhotoOrigin.camera);
    registerFallbackValue(buildVisit());
    registerFallbackValue(VisitType.observation);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    repository = MockVisitRepository();
    location = MockLocationService();
    renderer = FakeMapRenderer();
    when(location.current)
        .thenAnswer((_) async => const LocationFound(inside, 4.6));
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
    when(() => repository.deleteVisit(any())).thenAnswer((_) async {});
  });

  Future<void> open(WidgetTester tester, {Visit? visit}) async {
    await tester.pumpApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              Navigator.of(context)
                  .push(VisitFormPage.route(plot: plot, visit: visit)),
          child: const Text('open'),
        ),
      ),
      visits: repository,
      location: location,
      renderer: renderer,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('VisitFormPage', () {
    testWidgets('starts at the GPS position inside the plot', (tester) async {
      await open(tester);

      expect(find.text('New visit'), findsOneWidget);
      expect(find.text('GPS position, ±5 m'), findsOneWidget);
      expect(renderer.config.marker, inside);
      expect(renderer.config.plots, [MapPlot.of(plot)]);
    });

    testWidgets('warns about a position outside the plot', (tester) async {
      await open(tester);

      renderer.config.onTap!(outside);
      await tester.pumpAndSettle();

      expect(find.text('Position set on the map'), findsOneWidget);
      expect(find.textContaining('outside the plot'), findsOneWidget);
      expect(renderer.config.marker, outside);
    });

    testWidgets('lets the user tap the map without location', (tester) async {
      when(location.current).thenAnswer((_) async => const LocationDenied());
      await open(tester);

      expect(find.textContaining('permission was denied'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.byType(VisitFormPage), findsOneWidget);

      renderer.config.onTap!(inside);
      await tester.pumpAndSettle();
      expect(find.textContaining('permission was denied'), findsNothing);
    });

    testWidgets('records the visit and closes', (tester) async {
      await open(tester);

      await tester.tap(find.byType(DropdownButtonFormField<VisitType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Harvest').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Ripe');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(
        () => repository.createVisit(
          plotId: 'p1',
          type: VisitType.harvest,
          lat: inside.lat,
          lng: inside.lng,
          visitedAt: any(named: 'visitedAt'),
          notes: 'Ripe',
          accuracyM: 4.6,
        ),
      ).called(1);
      expect(find.byType(VisitFormPage), findsNothing);
    });

    testWidgets('edits and deletes a visit', (tester) async {
      await open(tester, visit: existing);

      expect(find.text('Edit visit'), findsOneWidget);
      expect(find.text('Leaves look dry'), findsOneWidget);
      verifyNever(location.current);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this visit?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      verify(() => repository.deleteVisit('v1')).called(1);
      expect(find.byType(VisitFormPage), findsNothing);
    });

    testWidgets('explains why a visit in conflict is not deleted', (
      tester,
    ) async {
      when(() => repository.deleteVisit(any()))
          .thenThrow(StateError('conflict'));
      await open(tester, visit: existing);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Resolve the conflict'), findsOneWidget);
      expect(find.byType(VisitFormPage), findsOneWidget);
    });

    testWidgets('keeps photos of a new visit and saves them with it', (
      tester,
    ) async {
      final photos = MockPhotoRepository();
      final source = MockPhotoSource();
      when(() => photos.watchPhotos(any())).thenAnswer((_) => Stream.value([]));
      when(
        () => photos.addPhoto(
          visitId: any(named: 'visitId'),
          fileName: any(named: 'fileName'),
          takenAt: any(named: 'takenAt'),
        ),
      ).thenAnswer(
        (_) async => Photo(
          id: 'ph1',
          visitId: existing.id,
          localPath: 'photo-1.jpg',
          remoteUrl: null,
          takenAt: null,
          version: 0,
          syncStatus: SyncStatus.pending,
        ),
      );
      when(() => source.pick(PhotoOrigin.camera)).thenAnswer((_) async => [1]);

      await tester.pumpApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                Navigator.of(context).push(VisitFormPage.route(plot: plot)),
            child: const Text('open'),
          ),
        ),
        visits: repository,
        location: location,
        renderer: renderer,
        photos: photos,
        photoSource: source,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // The form scrolls; the photos are at its end.
      await tester.scrollUntilVisible(
        find.byTooltip('Add photo'),
        100,
        scrollable: find
            .ancestor(of: find.text('Notes'), matching: find.byType(Scrollable))
            .first,
      );
      await tester.ensureVisible(find.byTooltip('Add photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      // Saving the image writes a real file, which needs real time: wait
      // until its thumbnail shows, for at most a few seconds.
      for (
        var i = 0;
        i < 200 && find.byTooltip('Delete').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(
        () => photos.addPhoto(
          visitId: existing.id,
          fileName: 'photo-1.jpg',
          takenAt: any(named: 'takenAt'),
        ),
      ).called(1);
    });

    testWidgets('picks a new date and time', (tester) async {
      await open(tester, visit: existing);

      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Dec 15, 2026'), findsOneWidget);
    });
  });
}
