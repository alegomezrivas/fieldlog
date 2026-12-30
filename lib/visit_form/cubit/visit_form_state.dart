part of 'visit_form_cubit.dart';

enum VisitFormStatus { editing, saving, saved, deleted, deleteBlocked, failure }

/// Where the position of the visit comes from, or why it could not be read.
enum LocationStatus { none, locating, gps, manual, denied, off, unavailable }

final class VisitFormState extends Equatable {
  const new({
    required this.visitedAt,
    this.type = VisitType.observation,
    this.notes = '',
    this.position,
    this.accuracyM,
    this.location = LocationStatus.none,
    this.status = VisitFormStatus.editing,
    this.showErrors = false,
    this.savedVisitId,
  });

  final VisitType type;
  final String notes;
  final DateTime visitedAt;
  final GeoPoint? position;

  /// GPS accuracy in metres, or null when the position was set by hand.
  final double? accuracyM;

  final LocationStatus location;
  final VisitFormStatus status;

  /// Whether to show what is missing, after a first attempt to save.
  final bool showErrors;

  /// The id of the visit once it is saved.
  final String? savedVisitId;

  bool get positionMissing => position == null;

  /// [accuracyM] can be cleared by passing null explicitly.
  VisitFormState copyWith({
    VisitType? type,
    String? notes,
    DateTime? visitedAt,
    GeoPoint? position,
    Object? accuracyM = _keep,
    LocationStatus? location,
    VisitFormStatus? status,
    bool? showErrors,
    String? savedVisitId,
  }) => VisitFormState(
    type: type ?? this.type,
    notes: notes ?? this.notes,
    visitedAt: visitedAt ?? this.visitedAt,
    position: position ?? this.position,
    accuracyM: identical(accuracyM, _keep)
        ? this.accuracyM
        : accuracyM as double?,
    location: location ?? this.location,
    // Any change brings the form back to editing after a failure.
    status: status ?? VisitFormStatus.editing,
    showErrors: showErrors ?? this.showErrors,
    savedVisitId: savedVisitId ?? this.savedVisitId,
  );

  @override
  List<Object?> get props => [
    type,
    notes,
    visitedAt,
    position,
    accuracyM,
    location,
    status,
    showErrors,
    savedVisitId,
  ];
}

const Object _keep = Object();
