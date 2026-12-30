import 'package:field_repository/src/models/photo.dart';

/// Reads and writes the photos of visits. The image files live in a folder
/// of the app; this repository stores their names.
abstract interface class PhotoRepository {
  /// Photos of a visit that are not deleted, oldest first, with their sync
  /// status.
  Stream<List<Photo>> watchPhotos(String visitId);

  /// Stores a photo whose image is already saved as [fileName] and queues it
  /// for the server.
  ///
  /// Throws a [StateError] if the visit does not exist or was deleted.
  Future<Photo> addPhoto({
    required String visitId,
    required String fileName,
    required DateTime takenAt,
  });

  /// Deletes the photo and queues the deletion if needed.
  ///
  /// Throws a [StateError] while the photo has an unresolved conflict.
  Future<void> deletePhoto(String id);

  /// Remembers that the image of a photo from the server was downloaded as
  /// [fileName]. Nothing is sent to the server.
  Future<void> setLocalFile(String id, String fileName);

  /// Names of every image file that a photo still uses, so the others can be
  /// removed from the folder.
  Future<Set<String>> fileNamesInUse();
}
