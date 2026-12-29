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
    final server = (await _load(file) ?? _seeded(clock()))..latency = latency;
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

  static Future<FakeSyncServer?> _load(File file) async {
    if (!file.existsSync()) return null;
    try {
      final json = jsonDecode(await file.readAsString());
      return FakeSyncServer.fromJson(json as Map<String, Object?>);
    } on FormatException {
      // A broken file only loses demo data: start again.
      return null;
    }
  }

  static FakeSyncServer _seeded(DateTime now) {
    final server = FakeSyncServer();
    for (final payload in demoPlotPayloads(now)) {
      server.editFromOtherDevice(
        RecordKey('plot', payload['id']! as String),
        payload,
      );
    }
    return server;
  }

  /// Writes a new file and then replaces the old one, so a crash never leaves
  /// half a file.
  Future<void> _save() async {
    final temporary = File('${_file.path}.tmp');
    await temporary.parent.create(recursive: true);
    await temporary.writeAsString(jsonEncode(server.toJson()), flush: true);
    await temporary.rename(_file.path);
  }
}
