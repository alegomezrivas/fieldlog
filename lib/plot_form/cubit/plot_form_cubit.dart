import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart' as geo;

part 'plot_form_state.dart';

/// Form to create a plot, or edit the `initial` one, with its outline drawn
/// on the map one corner at a time.
class PlotFormCubit extends Cubit<PlotFormState> {
  new({required this._repository, this._initial})
    : super(
        _initial == null
            ? const PlotFormState()
            : PlotFormState(
                name: _initial.name,
                crop: _initial.crop,
                boundary: _initial.boundary,
              ),
      );

  final PlotRepository _repository;
  final Plot? _initial;

  bool get isEditing => _initial != null;

  void nameChanged(String name) => emit(state.copyWith(name: name));

  void cropChanged(String crop) => emit(state.copyWith(crop: crop));

  void pointAdded(GeoPoint point) =>
      emit(state.copyWith(boundary: [...state.boundary, point]));

  void lastPointRemoved() {
    if (state.boundary.isEmpty) return;
    emit(
      state.copyWith(
        boundary: state.boundary.sublist(0, state.boundary.length - 1),
      ),
    );
  }

  void pointsCleared() => emit(state.copyWith(boundary: const []));

  Future<void> save() async {
    if (!state.isValid) {
      emit(state.copyWith(showErrors: true));
      return;
    }
    emit(state.copyWith(status: PlotFormStatus.saving));

    final name = state.name.trim();
    final crop = state.crop.trim();
    final area = double.parse(state.areaHa.toStringAsFixed(2));
    try {
      final initial = _initial;
      if (initial == null) {
        await _repository.createPlot(
          name: name,
          crop: crop,
          boundary: state.boundary,
          areaHa: area,
        );
      } else {
        await _repository.updatePlot(
          Plot(
            id: initial.id,
            name: name,
            crop: crop,
            boundary: state.boundary,
            areaHa: area,
            version: initial.version,
            updatedAt: initial.updatedAt,
            syncStatus: initial.syncStatus,
          ),
        );
      }
      emit(state.copyWith(status: PlotFormStatus.saved));
    } on Object catch (error, stackTrace) {
      // The repository refuses invalid data and deleted plots.
      addError(error, stackTrace);
      emit(state.copyWith(status: PlotFormStatus.failure));
    }
  }
}
