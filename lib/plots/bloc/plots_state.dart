part of 'plots_bloc.dart';

enum PlotsStatus { loading, ready, failure }

final class PlotsState extends Equatable {
  const new({this.status = PlotsStatus.loading, this.plots = const []});

  final PlotsStatus status;
  final List<Plot> plots;

  PlotsState copyWith({PlotsStatus? status, List<Plot>? plots}) =>
      PlotsState(status: status ?? this.status, plots: plots ?? this.plots);

  @override
  List<Object?> get props => [status, plots];
}
