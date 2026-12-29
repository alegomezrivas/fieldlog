// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mapTitle => 'Plots';

  @override
  String get mapLoading => 'Preparing the offline map…';

  @override
  String get mapError => 'The offline map could not be loaded.';

  @override
  String get retry => 'Try again';
}
