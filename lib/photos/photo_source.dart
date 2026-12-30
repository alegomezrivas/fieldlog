import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

enum PhotoOrigin { camera, gallery }

/// Gets the image of a new photo from the user.
abstract interface class PhotoSource {
  /// The JPEG bytes of the chosen image, or null if the user cancelled.
  Future<List<int>?> pick(PhotoOrigin origin);
}

/// Takes the image with the camera or the gallery and makes it smaller
/// before it is stored and uploaded.
final class DevicePhotoSource implements PhotoSource {
  const new({this.maxSide = 1600, this.quality = 80});

  /// The longest side of the stored image, in pixels.
  final int maxSide;
  final int quality;

  @override
  Future<List<int>?> pick(PhotoOrigin origin) async {
    final picked = await ImagePicker().pickImage(
      source: switch (origin) {
        PhotoOrigin.camera => ImageSource.camera,
        PhotoOrigin.gallery => ImageSource.gallery,
      },
    );
    if (picked == null) return null;

    // A field photo from a phone is often 4 to 8 MB. Compressed it is a few
    // hundred kB, which matters on a slow rural connection.
    final compressed = await FlutterImageCompress.compressWithFile(
      picked.path,
      minWidth: maxSide,
      minHeight: maxSide,
      quality: quality,
    );
    return compressed ?? await picked.readAsBytes();
  }
}
