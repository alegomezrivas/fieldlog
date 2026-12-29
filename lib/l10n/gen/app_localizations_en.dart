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

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get saveError => 'The changes could not be saved.';

  @override
  String get plotsTitle => 'Plots';

  @override
  String get showList => 'Show as list';

  @override
  String get showMap => 'Show on map';

  @override
  String get plotsEmpty => 'No plots yet. Draw the first one on the map.';

  @override
  String get plotsError => 'The plots could not be loaded.';

  @override
  String plotSubtitle(String crop, String area) {
    return '$crop · $area ha';
  }

  @override
  String areaValue(String area) {
    return '$area ha';
  }

  @override
  String get newPlot => 'New plot';

  @override
  String get editPlot => 'Edit plot';

  @override
  String get plotNameLabel => 'Name';

  @override
  String get plotCropLabel => 'Crop';

  @override
  String get plotAreaLabel => 'Area';

  @override
  String get plotNameRequired => 'Enter a name';

  @override
  String get plotBoundaryHint => 'Tap the map to add the corners of the plot';

  @override
  String get plotBoundaryRequired => 'Mark at least 3 corners on the map';

  @override
  String get undoPoint => 'Undo last corner';

  @override
  String get clearPoints => 'Clear outline';

  @override
  String deletePlotTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deletePlotMessage => 'Its visits are deleted too.';

  @override
  String get deletePlotConflict =>
      'Resolve the conflict of this plot before deleting it.';

  @override
  String get plotGone => 'This plot no longer exists.';

  @override
  String visitsTitle(int count) {
    return 'Visits ($count)';
  }

  @override
  String get visitsEmpty => 'No visits yet.';

  @override
  String get newVisit => 'New visit';

  @override
  String get editVisit => 'Edit visit';

  @override
  String get visitTypeLabel => 'Type';

  @override
  String get visitNotesLabel => 'Notes';

  @override
  String get visitDateLabel => 'Date';

  @override
  String get visitTypeObservation => 'Observation';

  @override
  String get visitTypeIrrigation => 'Irrigation';

  @override
  String get visitTypeTreatment => 'Treatment';

  @override
  String get visitTypeHarvest => 'Harvest';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String get locating => 'Finding your location…';

  @override
  String locationAccuracy(int meters) {
    return 'GPS position, ±$meters m';
  }

  @override
  String get locationManual => 'Position set on the map';

  @override
  String get locationMissing =>
      'Tap the map or use your location to set where the visit took place.';

  @override
  String get locationDenied =>
      'Location permission was denied. Tap the map to set the position.';

  @override
  String get locationOff =>
      'Location is turned off. Tap the map to set the position.';

  @override
  String get locationUnavailable =>
      'Your location could not be found. Tap the map to set the position.';

  @override
  String get outsidePlot =>
      'This position is outside the plot. Tap the map to correct it.';

  @override
  String get deleteVisitTitle => 'Delete this visit?';

  @override
  String get deleteVisitConflict =>
      'Resolve the conflict of this visit before deleting it.';

  @override
  String get syncStatusSynced => 'Up to date';

  @override
  String get syncStatusPending => 'Waiting to be sent';

  @override
  String get syncStatusConflict => 'In conflict';

  @override
  String get syncStatusFailed => 'Rejected by the server';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncSyncing => 'Syncing…';

  @override
  String get syncOffline =>
      'No connection to the server. It is retried shortly.';

  @override
  String get syncError => 'The sync failed. It is retried shortly.';

  @override
  String get syncAllSent => 'All changes are on the server.';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to be sent',
      one: '1 change waiting to be sent',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflicts to resolve',
      one: '1 conflict to resolve',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes rejected by the server',
      one: '1 change rejected by the server',
    );
    return '$_temp0';
  }

  @override
  String syncLastSynced(String time) {
    return 'Last sync: $time';
  }

  @override
  String get syncNever => 'Not synced yet.';

  @override
  String get syncNow => 'Sync now';
}
