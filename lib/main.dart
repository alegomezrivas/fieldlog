import 'package:drift_flutter/drift_flutter.dart';
import 'package:fieldlog/app/app.dart';
import 'package:fieldlog/bootstrap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final created = await createDependencies(
    database: driftDatabase(name: 'fieldlog'),
    dataDirectory: await getApplicationSupportDirectory(),
  );

  runApp(App(dependencies: created.dependencies));
}
