import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:fieldlog/sync_issues/bloc/sync_issues_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sync_engine/sync_engine.dart';

class MockPlotRepository extends Mock implements PlotRepository;

class MockVisitRepository extends Mock implements VisitRepository;

class MockLocationService extends Mock implements LocationService;

class MockPhotoRepository extends Mock implements PhotoRepository;

class MockPhotoSource extends Mock implements PhotoSource;

class MockSyncIssueActions extends Mock implements SyncIssueActions;

class MockDemoControls extends Mock implements DemoControls;

/// A photos folder in the temporary directory of the system.
PhotoFiles tempPhotoFiles() {
  var next = 0;
  return PhotoFiles(
    directory: Directory.systemTemp.createTempSync('photos'),
    newName: () => 'photo-${++next}',
  );
}

class MockSyncBloc extends MockBloc<SyncEvent, SyncState> implements SyncBloc;

class MockOfflineMapCubit extends MockCubit<OfflineMapState>
    implements OfflineMapCubit;

/// Records what the screens ask the map to show, in place of the native map
/// that does not run in widget tests.
final class FakeMapRenderer implements MapRenderer {
  FieldMapConfig? last;

  FieldMapConfig get config => last!;

  @override
  Widget render(FieldMapConfig config) {
    last = config;
    return const SizedBox.expand(key: Key('map'));
  }
}

const faroBoundary = [
  GeoPoint(lng: -7.9370, lat: 37.0440),
  GeoPoint(lng: -7.9335, lat: 37.0442),
  GeoPoint(lng: -7.9332, lat: 37.0462),
  GeoPoint(lng: -7.9368, lat: 37.0459),
];

Plot buildPlot({
  String id = 'p1',
  String name = 'North field',
  String crop = 'Citrus',
  List<GeoPoint> boundary = faroBoundary,
  double areaHa = 6.25,
  int version = 1,
  SyncStatus syncStatus = SyncStatus.synced,
}) => Plot(
  id: id,
  name: name,
  crop: crop,
  boundary: boundary,
  areaHa: areaHa,
  version: version,
  updatedAt: DateTime.utc(2026, 12, 29, 9),
  syncStatus: syncStatus,
);

Visit buildVisit({
  String id = 'v1',
  String plotId = 'p1',
  VisitType type = VisitType.irrigation,
  String notes = 'Drip line checked',
  double lat = 37.045,
  double lng = -7.935,
  double? accuracyM = 6,
  SyncStatus syncStatus = SyncStatus.synced,
}) => Visit(
  id: id,
  plotId: plotId,
  type: type,
  notes: notes,
  lat: lat,
  lng: lng,
  accuracyM: accuracyM,
  visitedAt: DateTime.utc(2026, 12, 28, 10, 30),
  version: 1,
  updatedAt: DateTime.utc(2026, 12, 28, 10, 30),
  syncStatus: syncStatus,
);

extension PumpApp on WidgetTester {
  /// Pumps [widget] with the providers that the app gives every screen.
  Future<void> pumpApp(
    Widget widget, {
    PlotRepository? plots,
    VisitRepository? visits,
    LocationService? location,
    PhotoRepository? photos,
    PhotoFiles? photoFiles,
    PhotoSource? photoSource,
    SyncIssueActions? issues,
    DemoControls? demo,
    SyncBloc? syncBloc,
    MapRenderer? renderer,
    Locale locale = const Locale('en'),
  }) {
    final mapCubit = MockOfflineMapCubit();
    when(() => mapCubit.state).thenReturn(const OfflineMapReady('style'));
    final photoRepository = photos ?? MockPhotoRepository();
    if (photos == null) {
      when(() => photoRepository.watchPhotos(any()))
          .thenAnswer((_) => Stream.value(const []));
    }
    final files = photoFiles ?? tempPhotoFiles();
    final sync = syncBloc ?? MockSyncBloc();
    if (syncBloc == null) when(() => sync.state).thenReturn(const SyncState());

    return pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<PlotRepository>.value(
            value: plots ?? MockPlotRepository(),
          ),
          RepositoryProvider<VisitRepository>.value(
            value: visits ?? MockVisitRepository(),
          ),
          RepositoryProvider<LocationService>.value(
            value: location ?? MockLocationService(),
          ),
          RepositoryProvider<PhotoRepository>.value(value: photoRepository),
          RepositoryProvider<PhotoFiles>.value(value: files),
          RepositoryProvider<PhotoSource>.value(
            value: photoSource ?? MockPhotoSource(),
          ),
          RepositoryProvider<PhotoImages>.value(
            value: PhotoImages(
              files: files,
              repository: photoRepository,
              download: (url) async => throw const SyncUnavailable('offline'),
            ),
          ),
          RepositoryProvider<SyncIssueActions>.value(
            value: issues ?? MockSyncIssueActions(),
          ),
          RepositoryProvider<DemoControls>.value(
            value: demo ?? MockDemoControls(),
          ),
          RepositoryProvider<MapRenderer>.value(
            value: renderer ?? FakeMapRenderer(),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<OfflineMapCubit>.value(value: mapCubit),
            BlocProvider<SyncBloc>.value(value: sync),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: widget,
          ),
        ),
      ),
    );
  }
}
