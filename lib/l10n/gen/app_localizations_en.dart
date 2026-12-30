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

  @override
  String get photosTitle => 'Photos';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get chooseFromGallery => 'Choose from the gallery';

  @override
  String get photoError => 'The photo could not be added or deleted.';

  @override
  String get photoOnServer =>
      'On the server. It downloads when there is a connection.';

  @override
  String get deletePhotoTitle => 'Delete this photo?';

  @override
  String get reviewChanges => 'Review changes';

  @override
  String get issuesTitle => 'Changes to review';

  @override
  String get issuesEmpty =>
      'Nothing to review. Every change is on the server or on its way.';

  @override
  String get issuePlot => 'Plot';

  @override
  String get issueVisit => 'Visit';

  @override
  String get issuePhoto => 'Photo';

  @override
  String get issueChangedElsewhere =>
      'Changed on another device since you edited it.';

  @override
  String get issueDeletedElsewhere =>
      'Deleted on another device since you edited it.';

  @override
  String issueRejected(String reason) {
    return 'Rejected by the server: $reason';
  }

  @override
  String get issueMine => 'Yours';

  @override
  String get issueTheirs => 'Server';

  @override
  String get issueDeleted => 'Deleted';

  @override
  String get keepMine => 'Keep mine';

  @override
  String get keepTheirs => 'Use the server\'s';

  @override
  String get retryChange => 'Send again';

  @override
  String get discardChange => 'Discard';

  @override
  String get issueActionError => 'That choice could not be applied. Try again.';

  @override
  String get moreOptions => 'More options';

  @override
  String get demoTitle => 'Demo panel';

  @override
  String get demoIntro =>
      'The server of this demo runs inside the app. Make it fail, or change data as if from another device, and watch how the app copes.';

  @override
  String demoStats(int records, int requests) {
    return '$records records on the server · $requests requests received';
  }

  @override
  String get demoNetwork => 'Network';

  @override
  String get demoOffline => 'No connection';

  @override
  String get demoOfflineHint =>
      'Every request fails as if there were no network.';

  @override
  String get demoFailureRate => 'Server errors (500)';

  @override
  String get demoLatency => 'Response time';

  @override
  String demoSeconds(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String get demoNextChange => 'Next change sent';

  @override
  String get demoLoseAnswer => 'Lose the answer';

  @override
  String get demoLoseAnswerHint =>
      'The server applies the change, but its answer never arrives. The app sends it again without duplicating it.';

  @override
  String get demoReject => 'Reject it';

  @override
  String get demoRejectHint =>
      'The server refuses the change. It waits in Changes to review.';

  @override
  String get demoOtherDevice => 'Another device';

  @override
  String get demoRenamePlot => 'Rename a plot';

  @override
  String get demoRenamePlotHint =>
      'Edit the same plot here before syncing to cause a conflict.';

  @override
  String get demoDeletePlot => 'Delete a plot';

  @override
  String get demoAddVisit => 'Add a visit';

  @override
  String get demoArmed => 'Done. It applies to the next change sent.';

  @override
  String get demoNoPlots => 'The server has no plots.';

  @override
  String demoRenamed(String name) {
    return '$name was renamed on another device.';
  }

  @override
  String demoDeleted(String name) {
    return '$name was deleted on another device.';
  }

  @override
  String demoVisitAdded(String name) {
    return 'A visit to $name was added on another device.';
  }
}
