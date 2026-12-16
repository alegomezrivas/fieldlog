import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Copies the bundled map to the device and returns a style that points to it.
///
/// MapLibre reads the tile archive, fonts and icons from absolute file paths,
/// so the Flutter assets have to exist as regular files first.
class OfflineMapInstaller {
  OfflineMapInstaller({
    required AssetBundle bundle,
    required Future<Directory> Function() supportDirectory,
    Future<List<String>> Function()? listAssets,
  }) : _bundle = bundle,
       _supportDirectory = supportDirectory,
       _listAssets = listAssets ?? (() => _manifestAssets(bundle));

  static const _assetRoot = 'assets/map/';
  static const _rootPlaceholder = '__MAP_ROOT__';

  /// Increase this number whenever anything in `assets/map` changes.
  static const _version = 1;

  final AssetBundle _bundle;
  final Future<Directory> Function() _supportDirectory;
  final Future<List<String>> Function() _listAssets;

  /// Installs the map if needed and returns its style as JSON.
  Future<String> install() async {
    final support = await _supportDirectory();
    final root = Directory(p.join(support.path, 'offline_map_v$_version'));
    // Written last, so an interrupted copy is repeated on the next start.
    final marker = File(p.join(root.path, '.complete'));

    if (!marker.existsSync()) {
      await _copyAssets(root);
      await marker.create(recursive: true);
    }

    final style = await _bundle.loadString('${_assetRoot}style.json');
    // The absolute path can change between app updates (iOS), so it is
    // resolved on every start instead of being stored in the style.
    final uri = root.absolute.uri.toString();
    final rootUri = uri.endsWith('/') ? uri.substring(0, uri.length - 1) : uri;
    return style.replaceAll(_rootPlaceholder, rootUri);
  }

  Future<void> _copyAssets(Directory root) async {
    for (final asset in await _listAssets()) {
      if (!asset.startsWith(_assetRoot)) continue;
      final relative = asset.substring(_assetRoot.length);
      final file = File(p.joinAll([root.path, ...relative.split('/')]));
      await file.parent.create(recursive: true);
      final data = await _bundle.load(asset);
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
  }

  static Future<List<String>> _manifestAssets(AssetBundle bundle) async {
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    return manifest.listAssets();
  }
}
