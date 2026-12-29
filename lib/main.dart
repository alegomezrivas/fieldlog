import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/demo/demo_sync_server.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/maplibre_renderer.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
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
  final engine = SyncEngine(
    store: DriftSyncStore(database: database, clock: clock),
    api: server,
    clock: clock,
  );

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
        location: const GeolocatorLocationService(),
        sync: engine.sync,
        outbox: SyncActivity(database).watch,
      ),
    ),
  );
}
