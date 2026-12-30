import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/demo/demo_sync_server.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/maplibre_renderer.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/sync_issues/bloc/sync_issues_bloc.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sync_engine/sync_engine.dart';
import 'package:uuid/uuid.dart';

/// Everything the app runs on, and the demo server behind it.
typedef Bootstrap = ({AppDependencies dependencies, DemoSyncServer server});

/// Builds the app over [database] and the files in [dataDirectory].
///
/// `main` passes the real database and folder of the app. The screenshot
/// test passes empty ones and fixed sources of position and photos.
Future<Bootstrap> createDependencies({
  required QueryExecutor database,
  required Directory dataDirectory,
  LocationService location = const GeolocatorLocationService(),
  PhotoSource photoSource = const DevicePhotoSource(),
  DateTime Function() clock = DateTime.now,
  Duration serverLatency = const Duration(milliseconds: 400),
}) async {
  const uuid = Uuid();
  String newId() => uuid.v4();

  final db = FieldDatabase(database);
  final server = await DemoSyncServer.open(
    File(p.join(dataDirectory.path, 'demo_server.json')),
    clock: clock,
    latency: serverLatency,
  );
  final photoFiles = PhotoFiles(
    directory: Directory(p.join(dataDirectory.path, 'photos')),
    newName: newId,
  );
  final photos = LocalPhotoRepository(database: db, clock: clock, newId: newId);
  final engine = SyncEngine(
    store: DriftSyncStore(
      database: db,
      clock: clock,
      readPhoto: photoFiles.read,
    ),
    api: server,
    clock: clock,
  );

  // Images of photos that no longer exist, for example deleted by a sync.
  unawaited(photos.fileNamesInUse().then(photoFiles.prune));

  final dependencies = AppDependencies(
    mapInstaller: OfflineMapInstaller(
      bundle: rootBundle,
      supportDirectory: () async => dataDirectory,
    ),
    mapRenderer: const MapLibreRenderer(),
    plots: LocalPlotRepository(database: db, clock: clock, newId: newId),
    visits: LocalVisitRepository(database: db, clock: clock, newId: newId),
    photos: photos,
    photoFiles: photoFiles,
    photoSource: photoSource,
    photoImages: PhotoImages(
      files: photoFiles,
      repository: photos,
      download: server.download,
    ),
    location: location,
    sync: engine.sync,
    outbox: SyncActivity(db).watch,
    issues: RepositoryIssueActions(
      ConflictResolver(database: db, newId: newId),
      SyncIssues(database: db, newId: newId),
    ),
    demo: DemoServerControls(server, clock: clock),
  );
  return (dependencies: dependencies, server: server);
}
