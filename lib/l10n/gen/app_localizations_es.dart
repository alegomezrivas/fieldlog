// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get mapTitle => 'Parcelas';

  @override
  String get mapLoading => 'Preparando el mapa sin conexión…';

  @override
  String get mapError => 'No se pudo cargar el mapa sin conexión.';

  @override
  String get retry => 'Reintentar';
}
