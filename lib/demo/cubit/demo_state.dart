part of 'demo_cubit.dart';

/// Something to tell the user once, after an action of the panel.
sealed class DemoEvent extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// A switch for the next change is set.
final class DemoArmed extends DemoEvent {
  const new();
}

final class DemoNoPlots extends DemoEvent {
  const new();
}

final class DemoPlotRenamed extends DemoEvent {
  const new(this.plotName);

  final String plotName;

  @override
  List<Object?> get props => [plotName];
}

final class DemoPlotDeleted extends DemoEvent {
  const new(this.plotName);

  final String plotName;

  @override
  List<Object?> get props => [plotName];
}

final class DemoVisitAdded extends DemoEvent {
  const new(this.plotName);

  final String plotName;

  @override
  List<Object?> get props => [plotName];
}

final class DemoState extends Equatable {
  const new({required this.settings, required this.stats, this.event});

  final DemoSettings settings;
  final ({int records, int requests}) stats;

  /// The result of the last action, shown once.
  final DemoEvent? event;

  /// Every change starts without an event, so each one is shown once.
  DemoState copyWith({
    DemoSettings? settings,
    ({int records, int requests})? stats,
    DemoEvent? event,
  }) => DemoState(
    settings: settings ?? this.settings,
    stats: stats ?? this.stats,
    event: event,
  );

  @override
  List<Object?> get props => [settings, stats, event];
}
