import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';

part 'offline_map_state.dart';

class OfflineMapCubit extends Cubit<OfflineMapState> {
  OfflineMapCubit({required OfflineMapInstaller installer})
    : _installer = installer,
      super(const OfflineMapLoading());

  final OfflineMapInstaller _installer;

  Future<void> load() async {
    emit(const OfflineMapLoading());
    try {
      final style = await _installer.install();
      if (!isClosed) emit(OfflineMapReady(style));
    } on Object catch (error, stackTrace) {
      addError(error, stackTrace);
      if (!isClosed) emit(const OfflineMapFailure());
    }
  }
}
