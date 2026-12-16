part of 'offline_map_cubit.dart';

sealed class OfflineMapState extends Equatable {
  const OfflineMapState();

  @override
  List<Object?> get props => [];
}

final class OfflineMapLoading extends OfflineMapState {
  const OfflineMapLoading();
}

final class OfflineMapReady extends OfflineMapState {
  const OfflineMapReady(this.style);

  /// Map style JSON whose sources are files on the device.
  final String style;

  @override
  List<Object?> get props => [style];
}

final class OfflineMapFailure extends OfflineMapState {
  const OfflineMapFailure();
}
