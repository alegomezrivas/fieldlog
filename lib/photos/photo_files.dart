import 'dart:io';

/// The folder where the app keeps the images of photos.
///
/// The database stores only file names, because iOS can move the folder of
/// the app when it is updated.
final class PhotoFiles {
  new({required this._directory, required this._newName});

  final Directory _directory;
  final String Function() _newName;

  /// Saves [bytes] as a new JPEG file and returns its name.
  Future<String> save(List<int> bytes) async {
    await _directory.create(recursive: true);
    final name = '${_newName()}.jpg';
    await fileOf(name).writeAsBytes(bytes, flush: true);
    return name;
  }

  File fileOf(String name) => File('${_directory.path}/$name');

  /// The bytes of [name], or null if the file is not there.
  Future<List<int>?> read(String name) async {
    final file = fileOf(name);
    return file.existsSync() ? await file.readAsBytes() : null;
  }

  /// Deletes every file that is not in [inUse], such as the image of a
  /// photo removed by a sync. Returns how many were deleted.
  Future<int> prune(Set<String> inUse) async {
    if (!_directory.existsSync()) return 0;
    var deleted = 0;
    await for (final entity in _directory.list()) {
      final name = entity.uri.pathSegments.last;
      if (entity is File && !inUse.contains(name)) {
        await entity.delete();
        deleted++;
      }
    }
    return deleted;
  }
}
