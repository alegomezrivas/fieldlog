import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fieldlog/demo/demo_controls.dart';

part 'demo_state.dart';

/// The demo panel: changes how the server behaves and acts as another
/// device.
class DemoCubit extends Cubit<DemoState> {
  new({required this._controls})
    : super(DemoState(settings: _controls.settings, stats: _controls.stats));

  final DemoControls _controls;

  void offlineChanged(bool offline) =>
      _apply(state.settings.copyWith(offline: offline));

  void failureRateChanged(double rate) =>
      _apply(state.settings.copyWith(failureRate: rate));

  void latencyChanged(Duration latency) =>
      _apply(state.settings.copyWith(latency: latency));

  void loseNextAnswer() {
    _controls.loseNextAnswer();
    _notify(const DemoArmed());
  }

  void rejectNextChange() {
    _controls.rejectNextChange();
    _notify(const DemoArmed());
  }

  Future<void> renamePlot() =>
      _elsewhere(_controls.renamePlotElsewhere, DemoPlotRenamed.new);

  Future<void> deletePlot() =>
      _elsewhere(_controls.deletePlotElsewhere, DemoPlotDeleted.new);

  Future<void> addVisit() =>
      _elsewhere(_controls.addVisitElsewhere, DemoVisitAdded.new);

  /// Reads the counters of the server again, after a sync.
  void refresh() => emit(state.copyWith(stats: _controls.stats));

  void _apply(DemoSettings settings) {
    _controls.settings = settings;
    emit(state.copyWith(settings: settings));
  }

  Future<void> _elsewhere(
    Future<String?> Function() action,
    DemoEvent Function(String plotName) event,
  ) async {
    final name = await action();
    emit(state.copyWith(stats: _controls.stats));
    _notify(name == null ? const DemoNoPlots() : event(name));
  }

  /// Emits [event] and clears it, so the same event twice shows twice.
  void _notify(DemoEvent event) {
    emit(state.copyWith(event: event));
    emit(state.copyWith());
  }
}
