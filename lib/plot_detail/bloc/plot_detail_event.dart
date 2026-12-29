part of 'plot_detail_bloc.dart';

sealed class PlotDetailEvent extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

final class PlotDetailSubscriptionRequested extends PlotDetailEvent {
  const new();
}

final class PlotDetailDeleteRequested extends PlotDetailEvent {
  const new();
}
