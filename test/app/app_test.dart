import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:fieldlog/plots/view/plots_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sync_engine/sync_engine.dart';

import '../helpers/helpers.dart';

class _MockInstaller extends Mock implements OfflineMapInstaller;

void main() {
  testWidgets('starts on the plots, with the map and the first sync', (
    tester,
  ) async {
    final installer = _MockInstaller();
    final plots = MockPlotRepository();
    final renderer = FakeMapRenderer();
    var rounds = 0;
    when(installer.install).thenAnswer((_) async => 'style');
    when(plots.watchPlots).thenAnswer((_) => Stream.value([buildPlot()]));

    await tester.pumpWidget(
      App(
        dependencies: AppDependencies(
          mapInstaller: installer,
          mapRenderer: renderer,
          plots: plots,
          visits: MockVisitRepository(),
          photos: MockPhotoRepository(),
          photoFiles: tempPhotoFiles(),
          photoSource: MockPhotoSource(),
          photoImages: PhotoImages(
            files: tempPhotoFiles(),
            repository: MockPhotoRepository(),
            download: (_) async => const [],
          ),
          location: MockLocationService(),
          issues: MockSyncIssueActions(),
          demo: MockDemoControls(),
          sync: () async {
            rounds++;
            return const SyncReport(outcome: SyncOutcome.completed);
          },
          outbox: () => Stream.value(const OutboxSummary()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(PlotsPage), findsOneWidget);
    expect(renderer.config.style, 'style');
    expect(renderer.config.plots, [MapPlot.of(buildPlot())]);
    expect(rounds, 1);

    // Coming back to the foreground syncs again.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(rounds, 2);

    // The sync timer is cancelled when the app goes away.
    await tester.pumpWidget(const SizedBox());
  });
}
