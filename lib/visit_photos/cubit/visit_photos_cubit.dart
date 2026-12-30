import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_source.dart';

part 'visit_photos_state.dart';

/// The photos of a visit.
///
/// A visit that is not saved yet cannot own photos, so its photos wait as
/// files until [attachTo] gives them the new visit.
class VisitPhotosCubit extends Cubit<VisitPhotosState> {
  new({
    required this._repository,
    required this._files,
    required this._source,
    this._visitId,
    this._clock = DateTime.now,
  }) : super(const VisitPhotosState()) {
    final visitId = _visitId;
    if (visitId != null) _watch(visitId);
  }

  final PhotoRepository _repository;
  final PhotoFiles _files;
  final PhotoSource _source;
  final DateTime Function() _clock;
  String? _visitId;
  StreamSubscription<List<Photo>>? _subscription;

  void _watch(String visitId) {
    _subscription = _repository
        .watchPhotos(visitId)
        .listen((photos) => emit(state.copyWith(photos: photos)));
  }

  Future<void> add(PhotoOrigin origin) async {
    emit(state.copyWith(busy: true));
    try {
      final bytes = await _source.pick(origin);
      if (bytes == null) {
        emit(state.copyWith(busy: false));
        return;
      }
      final name = await _files.save(bytes);
      final visitId = _visitId;
      if (visitId == null) {
        emit(state.copyWith(busy: false, staged: [...state.staged, name]));
      } else {
        await _repository.addPhoto(
          visitId: visitId,
          fileName: name,
          takenAt: _clock(),
        );
        emit(state.copyWith(busy: false));
      }
    } on Object catch (error, stackTrace) {
      // No camera, no permission or no space: the visit is still usable.
      addError(error, stackTrace);
      emit(state.copyWith(busy: false, failed: true));
      emit(state.copyWith(failed: false));
    }
  }

  /// Removes a photo of the saved visit.
  Future<void> delete(String photoId) async {
    try {
      await _repository.deletePhoto(photoId);
      // A photo in conflict waits until the conflict is resolved, and the
      // repository says so with a StateError.
      // ignore: avoid_catching_errors
    } on StateError {
      emit(state.copyWith(failed: true));
      emit(state.copyWith(failed: false));
    }
  }

  /// Drops a photo taken before the visit was saved. Its file is removed
  /// with the other unused files on the next start.
  void unstage(String fileName) =>
      emit(state.copyWith(staged: [...state.staged]..remove(fileName)));

  /// Gives the waiting photos to the visit that was just saved.
  Future<void> attachTo(String visitId) async {
    if (_visitId != null) return;
    _visitId = visitId;
    for (final name in state.staged) {
      try {
        await _repository.addPhoto(
          visitId: visitId,
          fileName: name,
          takenAt: _clock(),
        );
      } on Object catch (error, stackTrace) {
        // The visit is saved; one lost photo must not undo that.
        addError(error, stackTrace);
      }
    }
    emit(state.copyWith(staged: const []));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await super.close();
  }
}
