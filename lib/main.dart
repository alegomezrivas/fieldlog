import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    App(
      mapInstaller: OfflineMapInstaller(
        bundle: rootBundle,
        supportDirectory: getApplicationSupportDirectory,
      ),
    ),
  );
}
