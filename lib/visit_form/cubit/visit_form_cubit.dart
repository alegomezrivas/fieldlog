import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart' as geo;
import 'package:fieldlog/location/location_service.dart';

part 'visit_form_state.dart';

/// Form to record a visit to [plot], or edit the `initial` one.
///
/// The position comes from the GPS or from a tap on the map. A tap replaces
/// the GPS position and has no accuracy.
class VisitFormCubit extends Cubit<VisitFormState> {
  new({
    required this._repository,
    required this._location,
    required this.plot,
    this._initial,
    DateTime Function() clock = DateTime.now,
  }) : super(
         _initial == null
             ? VisitFormState(visitedAt: clock())
             : VisitFormState(
                 type: _initial.type,
                 notes: _initial.notes,
                 visitedAt: _initial.visitedAt,
                 position: GeoPoint(lng: _initial.lng, lat: _initial.lat),
                 accuracyM: _initial.accuracyM,
               ),
       );

  final VisitRepository _repository;
  final LocationService _location;
  final Plot plot;
  final Visit? _initial;

  bool get isEditing => _initial != null;

  /// Whether the position lies outside the plot, which is allowed but
  /// probably a mistake.
  bool get isOutsidePlot {
    final position = state.position;
    return position != null && !geo.ringContains(plot.boundary, position);
  }

  void typeChanged(VisitType type) => emit(state.copyWith(type: type));

  void notesChanged(String notes) => emit(state.copyWith(notes: notes));

  void dateChanged(DateTime visitedAt) =>
      emit(state.copyWith(visitedAt: visitedAt));

  void pointPicked(GeoPoint point) => emit(
    state.copyWith(
      position: point,
      accuracyM: null,
      location: LocationStatus.manual,
    ),
  );

  Future<void> locate() async {
    emit(state.copyWith(location: LocationStatus.locating));
    final result = await _location.current();
    if (isClosed) return;
    emit(switch (result) {
      LocationFound(:final point, :final accuracyM) => state.copyWith(
        position: point,
        accuracyM: accuracyM,
        location: LocationStatus.gps,
      ),
      LocationDenied() => state.copyWith(location: LocationStatus.denied),
      LocationServiceOff() => state.copyWith(location: LocationStatus.off),
      LocationUnavailable() => state.copyWith(
        location: LocationStatus.unavailable,
      ),
    });
  }

  Future<void> save() async {
    final position = state.position;
    if (position == null) {
      emit(state.copyWith(showErrors: true));
      return;
    }
    emit(state.copyWith(status: VisitFormStatus.saving));
    try {
      final initial = _initial;
      final String visitId;
      if (initial == null) {
        visitId = (await _repository.createVisit(
          plotId: plot.id,
          type: state.type,
          lat: position.lat,
          lng: position.lng,
          visitedAt: state.visitedAt,
          notes: state.notes.trim(),
          accuracyM: state.accuracyM,
        )).id;
      } else {
        visitId = initial.id;
        await _repository.updateVisit(
          Visit(
            id: initial.id,
            plotId: initial.plotId,
            type: state.type,
            notes: state.notes.trim(),
            lat: position.lat,
            lng: position.lng,
            accuracyM: state.accuracyM,
            visitedAt: state.visitedAt,
            version: initial.version,
            updatedAt: initial.updatedAt,
            syncStatus: initial.syncStatus,
          ),
        );
      }
      emit(
        state.copyWith(status: VisitFormStatus.saved, savedVisitId: visitId),
      );
    } on Object catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: VisitFormStatus.failure));
    }
  }

  Future<void> delete() async {
    final initial = _initial;
    if (initial == null) return;
    try {
      await _repository.deleteVisit(initial.id);
      emit(state.copyWith(status: VisitFormStatus.deleted));
      // The repository signals a refused delete with a StateError.
      // ignore: avoid_catching_errors
    } on StateError {
      // A visit in conflict must be resolved before it can be deleted.
      emit(state.copyWith(status: VisitFormStatus.deleteBlocked));
    }
  }
}
