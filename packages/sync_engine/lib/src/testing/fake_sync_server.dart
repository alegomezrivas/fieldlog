import 'dart:math';

import 'package:sync_engine/src/models.dart';
import 'package:sync_engine/src/sync_api.dart';

/// In-memory server with the rules a real one would follow, and switches to
/// cause the failures a real network has.
///
/// Records of type `visit` belong to the `plot` named in their `plotId`, and
/// records of type `photo` to the `visit` named in their `visitId`. A photo
/// can only be created once its file is uploaded, and never changes.
final class FakeSyncServer implements SyncApi {
  /// [seed] makes the random failures repeatable. Uploaded files go to
  /// [files], in memory unless another storage is given.
  new({int seed = 0, this.pageSize = 50, FileStorage? files})
    : _random = Random(seed),
      _files = files ?? MemoryFileStorage();

  /// Restores a server saved with [toJson]. The switches that cause failures
  /// are not saved and start off.
  factory fromJson(
    Map<String, Object?> json, {
    int seed = 0,
    int pageSize = 50,
    FileStorage? files,
  }) {
    final server = FakeSyncServer(seed: seed, pageSize: pageSize, files: files);
    for (final item in json['log']! as List<Object?>) {
      server._store(_recordFromJson(item! as Map<String, Object?>));
    }
    server._uploaded.addAll(
      (json['files'] as List<Object?>? ?? const []).cast<String>(),
    );
    final results = json['results']! as Map<String, Object?>;
    for (final MapEntry(:key, :value) in results.entries) {
      server._results[key] = _resultFromJson(value! as Map<String, Object?>);
    }
    return server;
  }

  final int pageSize;
  final Random _random;
  final FileStorage _files;

  /// When true, every request fails as if there were no connection.
  bool offline = false;

  /// Share of requests, from 0 to 1, that fail with a 500 error.
  double failureRate = 0;

  /// Delay added to every request.
  Duration latency = Duration.zero;

  int _loseResponses = 0;
  final List<String> _rejectReasons = [];

  final Map<RecordKey, RemoteRecord> _records = {};
  final Map<String, PushResult> _results = {};
  final Set<String> _uploaded = {};
  final List<RemoteRecord> _log = [];

  /// Requests received, including the ones that failed.
  int requests = 0;

  /// Applies the next [count] operations but fails their answers, as when the
  /// connection drops right after the server wrote the change.
  void loseNextResponses([int count = 1]) => _loseResponses += count;

  /// Rejects the next operation with [reason], as a 422 would.
  void rejectNext(String reason) => _rejectReasons.add(reason);

  /// Records that exist now, by key.
  Map<RecordKey, RemoteRecord> get liveRecords => {
    for (final entry in _records.entries)
      if (!entry.value.isDeleted) entry.key: entry.value,
  };

  RemoteRecord? recordOf(RecordKey key) => _records[key];

  /// The change log and the answers given to each operation id, enough to
  /// restore the server with [FakeSyncServer.fromJson].
  Map<String, Object?> toJson() => {
    'log': [for (final record in _log) _recordToJson(record)],
    'files': _uploaded.toList(),
    'results': {
      for (final MapEntry(:key, :value) in _results.entries)
        key: _resultToJson(value),
    },
  };

  /// Changes a record as another device would.
  void editFromOtherDevice(RecordKey key, Map<String, Object?> payload) =>
      _write(key, payload);

  /// Deletes a record as another device would.
  void deleteFromOtherDevice(RecordKey key) => _delete(key);

  @override
  Future<PushResult> push(PendingOperation operation) async {
    await _beforeRequest();

    final result = _results[operation.opId] ??= _apply(operation);

    if (_loseResponses > 0) {
      _loseResponses--;
      throw const SyncUnavailable('Connection lost before the answer');
    }
    return result;
  }

  @override
  Future<String> upload(RecordKey record, List<int> bytes) async {
    await _beforeRequest();
    final url = 'fake://files/${record.type}/${record.id}';
    await _files.write(url, bytes);
    _uploaded.add(url);
    return url;
  }

  @override
  Future<List<int>> download(String url) async {
    await _beforeRequest();
    final bytes = await _files.read(url);
    if (bytes == null) throw StateError('No file at $url');
    return bytes;
  }

  @override
  Future<ChangesPage> pull({String? cursor}) async {
    await _beforeRequest();

    final start = cursor == null ? 0 : int.parse(cursor);
    final end = min(start + pageSize, _log.length);
    return ChangesPage(
      changes: List.unmodifiable(_log.sublist(start, end)),
      cursor: '$end',
      hasMore: end < _log.length,
    );
  }

  Future<void> _beforeRequest() async {
    requests++;
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) throw const SyncUnavailable('No connection');
    if (failureRate > 0 && _random.nextDouble() < failureRate) {
      throw const SyncUnavailable('500 Internal Server Error');
    }
  }

  PushResult _apply(PendingOperation operation) {
    if (_rejectReasons.isNotEmpty) return Rejected(_rejectReasons.removeAt(0));

    final key = operation.record;
    final current = _records[key];

    switch (operation.kind) {
      case ChangeKind.create:
        if (current != null && !current.isDeleted) return Conflict(current);
        final parent = _parentOf(key, operation.payload);
        if (parent != null && (_records[parent]?.isDeleted ?? true)) {
          // The plot is gone, so this visit cannot exist.
          return Conflict(
            RemoteRecord(record: key, version: current?.version ?? 0),
          );
        }
        if (key.type == 'photo' && !_hasFile(operation.payload)) {
          return const Rejected('The file of the photo was not uploaded');
        }
        return Accepted(_write(key, operation.payload));

      case ChangeKind.update:
        if (current == null) return const Rejected('Record does not exist');
        if (key.type == 'photo') return const Rejected('Photos never change');
        if (current.isDeleted || current.version != operation.baseVersion) {
          return Conflict(current);
        }
        return Accepted(_write(key, operation.payload));

      case ChangeKind.delete:
        if (current == null || current.isDeleted) {
          return Accepted(current?.version ?? 0);
        }
        if (current.version != operation.baseVersion) return Conflict(current);
        return Accepted(_delete(key));
    }
  }

  RecordKey? _parentOf(RecordKey key, Map<String, Object?> payload) {
    final (type, field) = switch (key.type) {
      'visit' => ('plot', 'plotId'),
      'photo' => ('visit', 'visitId'),
      _ => (null, null),
    };
    final id = field == null ? null : payload[field];
    return type != null && id is String ? RecordKey(type, id) : null;
  }

  bool _hasFile(Map<String, Object?> payload) {
    final url = payload['remoteUrl'];
    return url is String && _uploaded.contains(url);
  }

  int _write(RecordKey key, Map<String, Object?> payload) {
    final version = (_records[key]?.version ?? 0) + 1;
    _store(RemoteRecord(record: key, version: version, payload: payload));
    return version;
  }

  int _delete(RecordKey key) {
    final version = (_records[key]?.version ?? 0) + 1;
    _store(RemoteRecord(record: key, version: version));

    // Visits are deleted with their plot, and photos with their visit.
    final (childType, field) = switch (key.type) {
      'plot' => ('visit', 'plotId'),
      'visit' => ('photo', 'visitId'),
      _ => (null, null),
    };
    if (childType != null) {
      for (final record in _records.values.toList()) {
        if (record.record.type == childType &&
            !record.isDeleted &&
            record.payload![field] == key.id) {
          _delete(record.record);
        }
      }
    }
    return version;
  }

  void _store(RemoteRecord record) {
    _records[record.record] = record;
    _log.add(record);
  }

  static Map<String, Object?> _recordToJson(RemoteRecord record) => {
    'type': record.record.type,
    'id': record.record.id,
    'version': record.version,
    'payload': record.payload,
  };

  static RemoteRecord _recordFromJson(Map<String, Object?> json) =>
      RemoteRecord(
        record: RecordKey(json['type']! as String, json['id']! as String),
        version: json['version']! as int,
        payload: json['payload'] as Map<String, Object?>?,
      );

  static Map<String, Object?> _resultToJson(PushResult result) =>
      switch (result) {
        Accepted(:final version) => {'type': 'accepted', 'version': version},
        Conflict(:final remote) => {
          'type': 'conflict',
          'remote': _recordToJson(remote),
        },
        Rejected(:final reason) => {'type': 'rejected', 'reason': reason},
      };

  static PushResult _resultFromJson(Map<String, Object?> json) =>
      switch (json['type']) {
        'accepted' => Accepted(json['version']! as int),
        'conflict' => Conflict(
          _recordFromJson(json['remote']! as Map<String, Object?>),
        ),
        'rejected' => Rejected(json['reason']! as String),
        final type => throw FormatException('Unknown result type $type'),
      };
}

/// Where a [FakeSyncServer] keeps uploaded files.
abstract interface class FileStorage {
  Future<void> write(String key, List<int> bytes);

  /// The bytes stored under [key], or null if there are none.
  Future<List<int>?> read(String key);
}

final class MemoryFileStorage implements FileStorage {
  final Map<String, List<int>> _files = {};

  @override
  Future<void> write(String key, List<int> bytes) async =>
      _files[key] = List.unmodifiable(bytes);

  @override
  Future<List<int>?> read(String key) async => _files[key];
}
