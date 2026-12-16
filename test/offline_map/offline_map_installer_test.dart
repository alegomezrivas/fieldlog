import 'dart:convert';
import 'dart:io';

import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.files);

  final Map<String, String> files;
  final List<String> loaded = [];

  @override
  Future<ByteData> load(String key) async {
    loaded.add(key);
    final content = files[key];
    if (content == null) throw StateError('Missing asset: $key');
    return ByteData.sublistView(utf8.encode(content));
  }
}

void main() {
  late Directory support;
  late _FakeBundle bundle;

  const archive = 'assets/map/faro.pmtiles';

  OfflineMapInstaller buildInstaller() => OfflineMapInstaller(
    bundle: bundle,
    supportDirectory: () async => support,
    listAssets: () async => bundle.files.keys.toList(),
  );

  setUp(() {
    support = Directory.systemTemp.createTempSync('fieldlog_map');
    bundle = _FakeBundle({
      'assets/map/style.json': '{"url":"pmtiles://__MAP_ROOT__/faro.pmtiles"}',
      archive: 'tiles',
      'assets/map/glyphs/NotoSans-Regular/0-255.pbf': 'glyphs',
      'assets/other.txt': 'not part of the map',
    });
  });

  tearDown(() => support.deleteSync(recursive: true));

  group('OfflineMapInstaller', () {
    test('copies every map asset and nothing else', () async {
      await buildInstaller().install();

      final names = support
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => p.basename(file.path));
      expect(
        names,
        unorderedEquals([
          '.complete',
          'style.json',
          'faro.pmtiles',
          '0-255.pbf',
        ]),
      );
    });

    test('returns a style that points to the copied archive', () async {
      final style = jsonDecode(await buildInstaller().install()) as Map;

      final url = style['url'] as String;
      expect(url, startsWith('pmtiles://file:///'));
      final file = File.fromUri(Uri.parse(url.replaceFirst('pmtiles://', '')));
      expect(file.readAsStringSync(), 'tiles');
    });

    test('does not copy the map again once it is installed', () async {
      await buildInstaller().install();
      bundle.loaded.clear();

      await buildInstaller().install();

      expect(bundle.loaded, isNot(contains(archive)));
    });

    test('repeats the copy after an interrupted install', () async {
      final tiles = bundle.files.remove(archive)!;
      final installer = OfflineMapInstaller(
        bundle: bundle,
        supportDirectory: () async => support,
        listAssets: () async => [archive],
      );
      await expectLater(installer.install(), throwsStateError);

      bundle.files[archive] = tiles;
      await installer.install();

      expect(bundle.loaded.where((asset) => asset == archive), hasLength(2));
    });
  });
}
