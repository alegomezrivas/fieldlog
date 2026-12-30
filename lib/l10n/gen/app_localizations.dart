import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @mapTitle.
  ///
  /// In en, this message translates to:
  /// **'Plots'**
  String get mapTitle;

  /// No description provided for @mapLoading.
  ///
  /// In en, this message translates to:
  /// **'Preparing the offline map…'**
  String get mapLoading;

  /// No description provided for @mapError.
  ///
  /// In en, this message translates to:
  /// **'The offline map could not be loaded.'**
  String get mapError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @saveError.
  ///
  /// In en, this message translates to:
  /// **'The changes could not be saved.'**
  String get saveError;

  /// No description provided for @plotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Plots'**
  String get plotsTitle;

  /// No description provided for @showList.
  ///
  /// In en, this message translates to:
  /// **'Show as list'**
  String get showList;

  /// No description provided for @showMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get showMap;

  /// No description provided for @plotsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No plots yet. Draw the first one on the map.'**
  String get plotsEmpty;

  /// No description provided for @plotsError.
  ///
  /// In en, this message translates to:
  /// **'The plots could not be loaded.'**
  String get plotsError;

  /// No description provided for @plotSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{crop} · {area} ha'**
  String plotSubtitle(String crop, String area);

  /// No description provided for @areaValue.
  ///
  /// In en, this message translates to:
  /// **'{area} ha'**
  String areaValue(String area);

  /// No description provided for @newPlot.
  ///
  /// In en, this message translates to:
  /// **'New plot'**
  String get newPlot;

  /// No description provided for @editPlot.
  ///
  /// In en, this message translates to:
  /// **'Edit plot'**
  String get editPlot;

  /// No description provided for @plotNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get plotNameLabel;

  /// No description provided for @plotCropLabel.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get plotCropLabel;

  /// No description provided for @plotAreaLabel.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get plotAreaLabel;

  /// No description provided for @plotNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get plotNameRequired;

  /// No description provided for @plotBoundaryHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to add the corners of the plot'**
  String get plotBoundaryHint;

  /// No description provided for @plotBoundaryRequired.
  ///
  /// In en, this message translates to:
  /// **'Mark at least 3 corners on the map'**
  String get plotBoundaryRequired;

  /// No description provided for @undoPoint.
  ///
  /// In en, this message translates to:
  /// **'Undo last corner'**
  String get undoPoint;

  /// No description provided for @clearPoints.
  ///
  /// In en, this message translates to:
  /// **'Clear outline'**
  String get clearPoints;

  /// No description provided for @deletePlotTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deletePlotTitle(String name);

  /// No description provided for @deletePlotMessage.
  ///
  /// In en, this message translates to:
  /// **'Its visits are deleted too.'**
  String get deletePlotMessage;

  /// No description provided for @deletePlotConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve the conflict of this plot before deleting it.'**
  String get deletePlotConflict;

  /// No description provided for @plotGone.
  ///
  /// In en, this message translates to:
  /// **'This plot no longer exists.'**
  String get plotGone;

  /// No description provided for @visitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Visits ({count})'**
  String visitsTitle(int count);

  /// No description provided for @visitsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No visits yet.'**
  String get visitsEmpty;

  /// No description provided for @newVisit.
  ///
  /// In en, this message translates to:
  /// **'New visit'**
  String get newVisit;

  /// No description provided for @editVisit.
  ///
  /// In en, this message translates to:
  /// **'Edit visit'**
  String get editVisit;

  /// No description provided for @visitTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get visitTypeLabel;

  /// No description provided for @visitNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get visitNotesLabel;

  /// No description provided for @visitDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get visitDateLabel;

  /// No description provided for @visitTypeObservation.
  ///
  /// In en, this message translates to:
  /// **'Observation'**
  String get visitTypeObservation;

  /// No description provided for @visitTypeIrrigation.
  ///
  /// In en, this message translates to:
  /// **'Irrigation'**
  String get visitTypeIrrigation;

  /// No description provided for @visitTypeTreatment.
  ///
  /// In en, this message translates to:
  /// **'Treatment'**
  String get visitTypeTreatment;

  /// No description provided for @visitTypeHarvest.
  ///
  /// In en, this message translates to:
  /// **'Harvest'**
  String get visitTypeHarvest;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @locating.
  ///
  /// In en, this message translates to:
  /// **'Finding your location…'**
  String get locating;

  /// No description provided for @locationAccuracy.
  ///
  /// In en, this message translates to:
  /// **'GPS position, ±{meters} m'**
  String locationAccuracy(int meters);

  /// No description provided for @locationManual.
  ///
  /// In en, this message translates to:
  /// **'Position set on the map'**
  String get locationManual;

  /// No description provided for @locationMissing.
  ///
  /// In en, this message translates to:
  /// **'Tap the map or use your location to set where the visit took place.'**
  String get locationMissing;

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission was denied. Tap the map to set the position.'**
  String get locationDenied;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off. Tap the map to set the position.'**
  String get locationOff;

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Your location could not be found. Tap the map to set the position.'**
  String get locationUnavailable;

  /// No description provided for @outsidePlot.
  ///
  /// In en, this message translates to:
  /// **'This position is outside the plot. Tap the map to correct it.'**
  String get outsidePlot;

  /// No description provided for @deleteVisitTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this visit?'**
  String get deleteVisitTitle;

  /// No description provided for @deleteVisitConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve the conflict of this visit before deleting it.'**
  String get deleteVisitConflict;

  /// No description provided for @syncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncStatusSynced;

  /// No description provided for @syncStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to be sent'**
  String get syncStatusPending;

  /// No description provided for @syncStatusConflict.
  ///
  /// In en, this message translates to:
  /// **'In conflict'**
  String get syncStatusConflict;

  /// No description provided for @syncStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Rejected by the server'**
  String get syncStatusFailed;

  /// No description provided for @syncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncTitle;

  /// No description provided for @syncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncSyncing;

  /// No description provided for @syncOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. It is retried shortly.'**
  String get syncOffline;

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'The sync failed. It is retried shortly.'**
  String get syncError;

  /// No description provided for @syncAllSent.
  ///
  /// In en, this message translates to:
  /// **'All changes are on the server.'**
  String get syncAllSent;

  /// No description provided for @syncPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to be sent} other{{count} changes waiting to be sent}}'**
  String syncPendingCount(int count);

  /// No description provided for @syncConflictCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 conflict to resolve} other{{count} conflicts to resolve}}'**
  String syncConflictCount(int count);

  /// No description provided for @syncFailedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change rejected by the server} other{{count} changes rejected by the server}}'**
  String syncFailedCount(int count);

  /// No description provided for @syncLastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String syncLastSynced(String time);

  /// No description provided for @syncNever.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet.'**
  String get syncNever;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @photosTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photosTitle;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from the gallery'**
  String get chooseFromGallery;

  /// No description provided for @photoError.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be added or deleted.'**
  String get photoError;

  /// No description provided for @photoOnServer.
  ///
  /// In en, this message translates to:
  /// **'On the server. It downloads when there is a connection.'**
  String get photoOnServer;

  /// No description provided for @deletePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this photo?'**
  String get deletePhotoTitle;

  /// No description provided for @reviewChanges.
  ///
  /// In en, this message translates to:
  /// **'Review changes'**
  String get reviewChanges;

  /// No description provided for @issuesTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes to review'**
  String get issuesTitle;

  /// No description provided for @issuesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to review. Every change is on the server or on its way.'**
  String get issuesEmpty;

  /// No description provided for @issuePlot.
  ///
  /// In en, this message translates to:
  /// **'Plot'**
  String get issuePlot;

  /// No description provided for @issueVisit.
  ///
  /// In en, this message translates to:
  /// **'Visit'**
  String get issueVisit;

  /// No description provided for @issuePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get issuePhoto;

  /// No description provided for @issueChangedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Changed on another device since you edited it.'**
  String get issueChangedElsewhere;

  /// No description provided for @issueDeletedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Deleted on another device since you edited it.'**
  String get issueDeletedElsewhere;

  /// No description provided for @issueRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected by the server: {reason}'**
  String issueRejected(String reason);

  /// No description provided for @issueMine.
  ///
  /// In en, this message translates to:
  /// **'Yours'**
  String get issueMine;

  /// No description provided for @issueTheirs.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get issueTheirs;

  /// No description provided for @issueDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get issueDeleted;

  /// No description provided for @keepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get keepMine;

  /// No description provided for @keepTheirs.
  ///
  /// In en, this message translates to:
  /// **'Use the server\'s'**
  String get keepTheirs;

  /// No description provided for @retryChange.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get retryChange;

  /// No description provided for @discardChange.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardChange;

  /// No description provided for @issueActionError.
  ///
  /// In en, this message translates to:
  /// **'That choice could not be applied. Try again.'**
  String get issueActionError;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @demoTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo panel'**
  String get demoTitle;

  /// No description provided for @demoIntro.
  ///
  /// In en, this message translates to:
  /// **'The server of this demo runs inside the app. Make it fail, or change data as if from another device, and watch how the app copes.'**
  String get demoIntro;

  /// No description provided for @demoStats.
  ///
  /// In en, this message translates to:
  /// **'{records} records on the server · {requests} requests received'**
  String demoStats(int records, int requests);

  /// No description provided for @demoNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get demoNetwork;

  /// No description provided for @demoOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get demoOffline;

  /// No description provided for @demoOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Every request fails as if there were no network.'**
  String get demoOfflineHint;

  /// No description provided for @demoFailureRate.
  ///
  /// In en, this message translates to:
  /// **'Server errors (500)'**
  String get demoFailureRate;

  /// No description provided for @demoLatency.
  ///
  /// In en, this message translates to:
  /// **'Response time'**
  String get demoLatency;

  /// No description provided for @demoSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String demoSeconds(double seconds);

  /// No description provided for @demoNextChange.
  ///
  /// In en, this message translates to:
  /// **'Next change sent'**
  String get demoNextChange;

  /// No description provided for @demoLoseAnswer.
  ///
  /// In en, this message translates to:
  /// **'Lose the answer'**
  String get demoLoseAnswer;

  /// No description provided for @demoLoseAnswerHint.
  ///
  /// In en, this message translates to:
  /// **'The server applies the change, but its answer never arrives. The app sends it again without duplicating it.'**
  String get demoLoseAnswerHint;

  /// No description provided for @demoReject.
  ///
  /// In en, this message translates to:
  /// **'Reject it'**
  String get demoReject;

  /// No description provided for @demoRejectHint.
  ///
  /// In en, this message translates to:
  /// **'The server refuses the change. It waits in Changes to review.'**
  String get demoRejectHint;

  /// No description provided for @demoOtherDevice.
  ///
  /// In en, this message translates to:
  /// **'Another device'**
  String get demoOtherDevice;

  /// No description provided for @demoRenamePlot.
  ///
  /// In en, this message translates to:
  /// **'Rename a plot'**
  String get demoRenamePlot;

  /// No description provided for @demoRenamePlotHint.
  ///
  /// In en, this message translates to:
  /// **'Edit the same plot here before syncing to cause a conflict.'**
  String get demoRenamePlotHint;

  /// No description provided for @demoDeletePlot.
  ///
  /// In en, this message translates to:
  /// **'Delete a plot'**
  String get demoDeletePlot;

  /// No description provided for @demoAddVisit.
  ///
  /// In en, this message translates to:
  /// **'Add a visit'**
  String get demoAddVisit;

  /// No description provided for @demoArmed.
  ///
  /// In en, this message translates to:
  /// **'Done. It applies to the next change sent.'**
  String get demoArmed;

  /// No description provided for @demoNoPlots.
  ///
  /// In en, this message translates to:
  /// **'The server has no plots.'**
  String get demoNoPlots;

  /// No description provided for @demoRenamed.
  ///
  /// In en, this message translates to:
  /// **'{name} was renamed on another device.'**
  String demoRenamed(String name);

  /// No description provided for @demoDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} was deleted on another device.'**
  String demoDeleted(String name);

  /// No description provided for @demoVisitAdded.
  ///
  /// In en, this message translates to:
  /// **'A visit to {name} was added on another device.'**
  String demoVisitAdded(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
