import 'dart:async';
import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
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
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:uuid/uuid.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DateTime clock() => DateTime.now();
  const uuid = Uuid();
  String newId() => uuid.v4();

  final supportDirectory = await getApplicationSupportDirectory();
  final database = FieldDatabase(driftDatabase(name: 'fieldlog'));
  final server = await DemoSyncServer.open(
    File(p.join(supportDirectory.path, 'demo_server.json')),
    clock: clock,
  );
  final photoFiles = PhotoFiles(
    directory: Directory(p.join(supportDirectory.path, 'photos')),
    newName: newId,
  );
  final photos = LocalPhotoRepository(
    database: database,
    clock: clock,
    newId: newId,
  );
  final engine = SyncEngine(
    store: DriftSyncStore(
      database: database,
      clock: clock,
      readPhoto: photoFiles.read,
    ),
    api: server,
    clock: clock,
  );

  // Images of photos that no longer exist, for example deleted by a sync.
  unawaited(photos.fileNamesInUse().then(photoFiles.prune));

  runApp(
    App(
      dependencies: AppDependencies(
        mapInstaller: OfflineMapInstaller(
          bundle: rootBundle,
          supportDirectory: getApplicationSupportDirectory,
        ),
        mapRenderer: const MapLibreRenderer(),
        plots: LocalPlotRepository(
          database: database,
          clock: clock,
          newId: newId,
        ),
        visits: LocalVisitRepository(
          database: database,
          clock: clock,
          newId: newId,
        ),
        photos: photos,
        photoFiles: photoFiles,
        photoSource: const DevicePhotoSource(),
        photoImages: PhotoImages(
          files: photoFiles,
          repository: photos,
          download: server.download,
        ),
        location: const GeolocatorLocationService(),
        sync: engine.sync,
        outbox: SyncActivity(database).watch,
        issues: RepositoryIssueActions(
          ConflictResolver(database: database, newId: newId),
          SyncIssues(database: database, newId: newId),
        ),
        demo: DemoServerControls(server),
      ),
    ),
  );
}
