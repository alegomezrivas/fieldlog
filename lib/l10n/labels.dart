import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Text for values of the domain, in the language of the app.
extension DomainLabels on AppLocalizations {
  String visitType(VisitType type) => switch (type) {
    VisitType.observation => visitTypeObservation,
    VisitType.irrigation => visitTypeIrrigation,
    VisitType.treatment => visitTypeTreatment,
    VisitType.harvest => visitTypeHarvest,
  };

  String syncStatus(SyncStatus status) => switch (status) {
    SyncStatus.synced => syncStatusSynced,
    SyncStatus.pending => syncStatusPending,
    SyncStatus.conflict => syncStatusConflict,
    SyncStatus.failed => syncStatusFailed,
  };

  /// An area in hectares with up to two decimals, as in "3.25".
  String area(double hectares) =>
      NumberFormat('#,##0.##', localeName).format(hectares);

  /// A date and time, as in "29 Dec 2026, 10:30".
  String dateTime(DateTime value) =>
      DateFormat.yMMMd(localeName).add_Hm().format(value.toLocal());
}

extension VisitTypeIcon on VisitType {
  IconData get icon => switch (this) {
    VisitType.observation => Icons.visibility_outlined,
    VisitType.irrigation => Icons.water_drop_outlined,
    VisitType.treatment => Icons.science_outlined,
    VisitType.harvest => Icons.agriculture_outlined,
  };
}
