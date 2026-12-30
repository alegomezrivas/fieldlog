part of 'visit_photos_cubit.dart';

final class VisitPhotosState extends Equatable {
  const new({
    this.photos = const [],
    this.staged = const [],
    this.busy = false,
    this.failed = false,
  });

  /// Photos of the saved visit.
  final List<Photo> photos;

  /// File names of photos taken before the visit was saved.
  final List<String> staged;

  /// Whether a photo is being taken or stored.
  final bool busy;

  /// True for one state after a photo could not be added or deleted.
  final bool failed;

  VisitPhotosState copyWith({
    List<Photo>? photos,
    List<String>? staged,
    bool? busy,
    bool? failed,
  }) => VisitPhotosState(
    photos: photos ?? this.photos,
    staged: staged ?? this.staged,
    busy: busy ?? this.busy,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [photos, staged, busy, failed];
}
