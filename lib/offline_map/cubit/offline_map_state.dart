part of 'offline_map_cubit.dart';

sealed class OfflineMapState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

final class OfflineMapLoading extends OfflineMapState {
  const new();
}

final class OfflineMapReady extends OfflineMapState {
  const new(this.style);

  /// Map style JSON whose sources are files on the device.
  final String style;

  @override
  List<Object?> get props => [style];
}

final class OfflineMapFailure extends OfflineMapState {
  const new();
}
