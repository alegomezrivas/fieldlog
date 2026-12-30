import 'dart:convert';
import 'dart:io';

import 'package:fieldlog/demo/demo_plots.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';

/// The server of the demo: a [FakeSyncServer] that lives in the app and is
/// saved to a file after every request, so its data survives a restart.
///
/// The app talks to it through [SyncApi] only, so a real server can take its
/// place without other changes.
final class DemoSyncServer implements SyncApi {
  new _(this.server, this._file);

  /// Opens the server saved in [file], or starts one that holds the demo
  /// plots.
  static Future<DemoSyncServer> open(
    File file, {
    required DateTime Function() clock,
    Duration latency = const Duration(milliseconds: 400),
  }) async {
    final files = DirectoryFileStorage(
      Directory('${file.parent.path}/demo_server_files'),
    );
    final server = (await _load(file, files) ?? _seeded(clock(), files))
      ..latency = latency;
    final demo = DemoSyncServer._(server, file);
    await demo._save();
    return demo;
  }

  /// The server itself, with the switches that cause failures.
  final FakeSyncServer server;
  final File _file;

  @override
  Future<PushResult> push(PendingOperation operation) async {
    try {
      return await server.push(operation);
    } finally {
      await _save();
    }
  }

  @override
  Future<ChangesPage> pull({String? cursor}) => server.pull(cursor: cursor);

  @override
  Future<String> upload(RecordKey record, List<int> bytes) async {
    try {
      return await server.upload(record, bytes);
    } finally {
      await _save();
    }
  }

  @override
  Future<List<int>> download(String url) => server.download(url);

  static Future<FakeSyncServer?> _load(File file, FileStorage files) async {
    if (!file.existsSync()) return null;
    try {
      final json = jsonDecode(await file.readAsString());
      return FakeSyncServer.fromJson(
        json as Map<String, Object?>,
        files: files,
      );
    } on FormatException {
      // A broken file only loses demo data: start again.
      return null;
    }
  }

  static FakeSyncServer _seeded(DateTime now, FileStorage files) {
    final server = FakeSyncServer(files: files);
    for (final payload in demoPlotPayloads(now)) {
      server.editFromOtherDevice(
        RecordKey('plot', payload['id']! as String),
        payload,
      );
    }
    return server;
  }

  /// Saves changes made directly on [server], such as by the demo panel.
  Future<void> persist() => _save();

  /// Writes a new file and then replaces the old one, so a crash never leaves
  /// half a file.
  Future<void> _save() async {
    final temporary = File('${_file.path}.tmp');
    await temporary.parent.create(recursive: true);
    await temporary.writeAsString(jsonEncode(server.toJson()), flush: true);
    await temporary.rename(_file.path);
  }
}

/// Keeps the files of the demo server in a folder of the app.
final class DirectoryFileStorage implements FileStorage {
  new(this._directory);

  final Directory _directory;

  @override
  Future<void> write(String key, List<int> bytes) async {
    await _directory.create(recursive: true);
    await _file(key).writeAsBytes(bytes, flush: true);
  }

  @override
  Future<List<int>?> read(String key) async {
    final file = _file(key);
    return file.existsSync() ? await file.readAsBytes() : null;
  }

  /// Turns an address into a safe file name.
  File _file(String key) => File(
    '${_directory.path}/${key.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_')}',
  );
}
