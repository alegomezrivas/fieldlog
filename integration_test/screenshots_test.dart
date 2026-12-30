// A tour of the app on a real device that stops on each screen of the
// README. `tool/screenshots.sh` takes the picture from the host each time it
// sees a SCREENSHOT line in the log, so the native map is in it too.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/bootstrap.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/plot_form/cubit/plot_form_cubit.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:fieldlog/plots/view/plots_page.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sync_engine/sync_engine.dart';

/// The middle of the demo plot "Olival de Estoi".
const _inOlival = GeoPoint(lng: -7.8952, lat: 37.0848);

final class _FixedLocation implements LocationService {
  const new();

  @override
  Future<LocationResult> current() async => const LocationFound(_inOlival, 4);
}

/// Paints an olive grove, so the tour needs no camera and no photo with
/// rights of others.
final class _PaintedPhotos implements PhotoSource {
  @override
  Future<List<int>?> pick(PhotoOrigin origin) => paintGrove();
}

Future<List<int>> paintGrove() async {
  const size = Size(800, 600);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            const Color(0xFF9CC9E8),
            const Color(0xFFE8F1D8),
            const Color(0xFFB9A46A),
            const Color(0xFF8C7A45),
          ],
          [0, 0.4, 0.41, 1],
        ),
    );
  for (var row = 0; row < 4; row++) {
    for (var column = 0; column < 7; column++) {
      final y = 280.0 + row * 80;
      final x = 60.0 + column * 115 + (row.isOdd ? 50 : 0);
      final radius = 26.0 + row * 8;
      canvas
        ..drawRect(
          Rect.fromLTWH(x - 4, y, 8, radius * 0.9),
          Paint()..color = const Color(0xFF5B4630),
        )
        ..drawCircle(
          Offset(x, y),
          radius,
          Paint()..color = const Color(0xFF4F6B2F),
        );
    }
  }
  final image = await recorder.endRecording().toImage(800, 600);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tour of the app for the README', (tester) async {
    final directory = await Directory.systemTemp.createTemp('fieldlog_tour');
    final created = await createDependencies(
      database: NativeDatabase(File('${directory.path}/fieldlog.sqlite')),
      dataDirectory: directory,
      location: const _FixedLocation(),
      photoSource: _PaintedPhotos(),
      serverLatency: const Duration(milliseconds: 300),
    );
    final deps = created.dependencies;
    final demo = deps.demo;

    Future<void> waitFor(Finder finder) async {
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (finder.evaluate().isEmpty) {
        if (DateTime.now().isAfter(end)) fail('Timed out waiting: $finder');
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> waitGone(Finder finder) async {
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (finder.evaluate().isNotEmpty) {
        if (DateTime.now().isAfter(end)) fail('Still there: $finder');
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> idle([int seconds = 2]) async {
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name, {int settle = 2}) async {
      await idle(settle);
      debugPrint('SCREENSHOT $name');
      // The host takes the picture meanwhile.
      await idle(3);
    }

    SyncBloc syncBloc() => tester.element(find.byType(PlotsView)).read();

    Future<void> syncNow() => syncBloc().syncNow();

    // 1. The demo plots arrive with the first sync, on the offline map.
    await tester.pumpWidget(App(dependencies: deps));
    await waitFor(find.byType(PlotsView));
    await syncNow();

    // Some visits to one plot, one with a photo, as the user would add them.
    final now = DateTime.now();
    final visits = [
      for (final (type, notes, hoursAgo) in [
        (VisitType.observation, 'New shoots on the south rows', 50),
        (VisitType.irrigation, 'Drip line checked, two emitters cleaned', 26),
        (VisitType.harvest, 'Early olives ripe on the east side', 3),
      ])
        await deps.visits.createVisit(
          plotId: 'demo-plot-2',
          type: type,
          lat: _inOlival.lat,
          lng: _inOlival.lng,
          accuracyM: 4,
          notes: notes,
          visitedAt: now.subtract(Duration(hours: hoursAgo)),
        ),
    ];
    await deps.photos.addPhoto(
      visitId: visits.last.id,
      fileName: await deps.photoFiles.save(await paintGrove()),
      takenAt: now,
    );
    await syncNow();
    await shot('01_map', settle: 8);

    // 2. The same plots as a list.
    await tester.tap(find.byTooltip('Show as list'));
    await shot('02_list');

    // 3. A plot with its visits.
    await tester.tap(find.text('Olival de Estoi'));
    await waitFor(find.text('Visits (3)'));
    await shot('03_plot_detail', settle: 5);

    // 4. A visit with its GPS position and photo.
    await tester.tap(find.text('Harvest'));
    await waitFor(find.text('Edit visit'));
    await shot('04_visit', settle: 5);
    await tester.pageBack();
    await idle(1);
    await tester.pageBack();
    await idle(1);

    // 5. A new plot drawn corner by corner.
    await tester.tap(find.text('New plot'));
    await waitFor(find.byType(PlotFormView));
    final form = tester
        .element(find.byType(PlotFormView))
        .read<PlotFormCubit>();
    const corners = [
      GeoPoint(lng: -7.9290, lat: 37.0628),
      GeoPoint(lng: -7.9252, lat: 37.0624),
      GeoPoint(lng: -7.9246, lat: 37.0650),
      GeoPoint(lng: -7.9268, lat: 37.0662),
      GeoPoint(lng: -7.9293, lat: 37.0652),
    ];
    corners.forEach(form.pointAdded);
    await tester.enterText(find.byType(TextFormField).first, 'Horta Nova');
    await tester.enterText(find.byType(TextFormField).last, 'Vegetables');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await shot('05_new_plot', settle: 5);
    await tester.tap(find.text('Save'));
    await waitGone(find.byType(PlotFormView));
    await syncNow();

    // 6. Without a connection, a change waits in the outbox.
    demo.settings = demo.settings.copyWith(offline: true);
    final almond = (await deps.plots.watchPlots().first).firstWhere(
      (plot) => plot.id == 'demo-plot-3',
    );
    await deps.plots.updatePlot(
      Plot(
        id: almond.id,
        name: 'Amendoal Norte',
        crop: almond.crop,
        boundary: almond.boundary,
        areaHa: almond.areaHa,
        version: almond.version,
        updatedAt: almond.updatedAt,
        syncStatus: almond.syncStatus,
      ),
    );
    await syncNow();
    await tester.tap(find.byTooltip('Sync'));
    await shot('06_sync_status');
    await tester.tapAt(const Offset(20, 100));
    await idle(1);

    // 7. Another device renamed the same plot: a conflict to resolve.
    created.server.server.editFromOtherDevice(
      const RecordKey('plot', 'demo-plot-3'),
      {
        ...created.server.server
            .recordOf(const RecordKey('plot', 'demo-plot-3'))!
            .payload!,
        'name': 'Amendoal da Conceição (lote B)',
        'crop': 'Almond, young trees',
      },
    );
    demo.settings = demo.settings.copyWith(offline: false);
    await syncNow();
    await tester.tap(find.byTooltip('More options'));
    await idle(1);
    await tester.tap(find.text('Review changes'));
    await waitFor(find.text('Keep mine'));
    await shot('07_conflict');
    await tester.pageBack();
    await idle(1);

    // 8. The panel that makes the demo server fail.
    await tester.tap(find.byTooltip('More options'));
    await idle(1);
    await tester.tap(find.text('Demo panel'));
    await waitFor(find.text('No connection'));
    await shot('08_demo_panel');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
