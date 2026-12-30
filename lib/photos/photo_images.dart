import 'dart:io';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/photos/photo_files.dart';

/// Downloads a file the server stored, by its address.
typedef FileDownloader = Future<List<int>> Function(String url);

/// Finds the image file of a photo, and downloads it first when the photo
/// came from the server.
final class PhotoImages {
  new({
    required this._files,
    required this._repository,
    required this._download,
  });

  final PhotoFiles _files;
  final PhotoRepository _repository;
  final FileDownloader _download;

  /// The image of [photo], or null if it is not on the device and cannot be
  /// downloaded now.
  Future<File?> fileOf(Photo photo) async {
    final localPath = photo.localPath;
    if (localPath != null) {
      final file = _files.fileOf(localPath);
      if (file.existsSync()) return file;
    }

    final url = photo.remoteUrl;
    if (url == null) return null;
    try {
      final name = await _files.save(await _download(url));
      await _repository.setLocalFile(photo.id, name);
      return _files.fileOf(name);
    } on Exception {
      // No connection: the thumbnail shows that the image is on the server.
      return null;
      // The server answers a missing file with a StateError.
      // ignore: avoid_catching_errors
    } on StateError {
      return null;
    }
  }
}
