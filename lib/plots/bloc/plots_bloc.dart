import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';

part 'plots_event.dart';
part 'plots_state.dart';

/// Keeps the list of plots up to date with the local database.
class PlotsBloc extends Bloc<PlotsEvent, PlotsState> {
  new({required this._repository}) : super(const PlotsState()) {
    on<PlotsSubscriptionRequested>(_onSubscriptionRequested);
  }

  final PlotRepository _repository;

  Future<void> _onSubscriptionRequested(
    PlotsSubscriptionRequested event,
    Emitter<PlotsState> emit,
  ) async {
    emit(const PlotsState());
    await emit.forEach<List<Plot>>(
      _repository.watchPlots(),
      onData: (plots) => PlotsState(status: PlotsStatus.ready, plots: plots),
      onError: (error, stackTrace) {
        addError(error, stackTrace);
        return state.copyWith(status: PlotsStatus.failure);
      },
    );
  }
}
