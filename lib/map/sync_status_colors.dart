import 'package:field_repository/field_repository.dart';
import 'package:material_ui/material_ui.dart';

extension SyncStatusColors on SyncStatus {
  /// Color that marks a record with this status, on maps and badges.
  Color color(ColorScheme scheme) => switch (this) {
    SyncStatus.synced => scheme.primary,
    SyncStatus.pending => const Color(0xFFF9A825),
    SyncStatus.conflict => scheme.error,
    SyncStatus.failed => scheme.error,
  };
}
