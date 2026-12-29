part of 'plot_detail_bloc.dart';

enum PlotDetailStatus {
  loading,
  ready,

  /// The plot no longer exists.
  gone,
}

final class PlotDetailState extends Equatable {
  const new({
    this.status = PlotDetailStatus.loading,
    this.plot,
    this.visits = const [],
    this.deleteBlocked = false,
  });

  final PlotDetailStatus status;
  final Plot? plot;
  final List<Visit> visits;

  /// True for one state after a delete was refused because of a conflict.
  final bool deleteBlocked;

  PlotDetailState copyWith({
    PlotDetailStatus? status,
    Plot? plot,
    List<Visit>? visits,
    bool? deleteBlocked,
  }) => PlotDetailState(
    status: status ?? this.status,
    plot: plot ?? this.plot,
    visits: visits ?? this.visits,
    deleteBlocked: deleteBlocked ?? this.deleteBlocked,
  );

  @override
  List<Object?> get props => [status, plot, visits, deleteBlocked];
}
