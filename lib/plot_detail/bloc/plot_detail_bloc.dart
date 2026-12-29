import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';

part 'plot_detail_event.dart';
part 'plot_detail_state.dart';

/// A plot and its visits, kept up to date, and the deletion of the plot.
class PlotDetailBloc extends Bloc<PlotDetailEvent, PlotDetailState> {
  new({required this._plotId, required this._plots, required this._visits})
    : super(const PlotDetailState()) {
    on<PlotDetailSubscriptionRequested>(_onSubscriptionRequested);
    on<PlotDetailDeleteRequested>(_onDeleteRequested);
  }

  final String _plotId;
  final PlotRepository _plots;
  final VisitRepository _visits;

  Future<void> _onSubscriptionRequested(
    PlotDetailSubscriptionRequested event,
    Emitter<PlotDetailState> emit,
  ) async {
    await Future.wait([
      emit.forEach<List<Plot>>(
        _plots.watchPlots(),
        onData: (plots) {
          final plot = plots.where((p) => p.id == _plotId).firstOrNull;
          // Deleted here, by a sync, or while the delete was being saved.
          if (plot == null) {
            return state.copyWith(status: PlotDetailStatus.gone);
          }
          return state.copyWith(status: PlotDetailStatus.ready, plot: plot);
        },
      ),
      emit.forEach<List<Visit>>(
        _visits.watchVisits(_plotId),
        onData: (visits) => state.copyWith(visits: visits),
      ),
    ]);
  }

  Future<void> _onDeleteRequested(
    PlotDetailDeleteRequested event,
    Emitter<PlotDetailState> emit,
  ) async {
    try {
      await _plots.deletePlot(_plotId);
      // The repository signals a refused delete with a StateError.
      // ignore: avoid_catching_errors
    } on StateError {
      // A plot in conflict must be resolved before it can be deleted.
      emit(state.copyWith(deleteBlocked: true));
      emit(state.copyWith(deleteBlocked: false));
    }
  }
}
