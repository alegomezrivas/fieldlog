import 'package:fieldlog/l10n/gen/app_localizations.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:fieldlog/offline_map/view/offline_map_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const App({required this.mapInstaller, super.key});

  final OfflineMapInstaller mapInstaller;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: mapInstaller,
      child: MaterialApp(
        title: 'FieldLog',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF175A3C)),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OfflineMapPage(),
      ),
    );
  }
}
