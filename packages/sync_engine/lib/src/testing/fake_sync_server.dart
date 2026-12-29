import 'dart:math';

import 'package:sync_engine/src/models.dart';
import 'package:sync_engine/src/sync_api.dart';

/// In-memory server with the rules a real one would follow, and switches to
/// cause the failures a real network has.
///
/// Records of type `visit` belong to the `plot` named in their `plotId`.
final class FakeSyncServer implements SyncApi {
  /// [seed] makes the random failures repeatable.
  new({int seed = 0, this.pageSize = 50}) : _random = Random(seed);

  final int pageSize;
  final Random _random;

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
        return Accepted(_write(key, operation.payload));

      case ChangeKind.update:
        if (current == null) return const Rejected('Record does not exist');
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
    if (key.type != 'visit') return null;
    final plotId = payload['plotId'];
    return plotId is String ? RecordKey('plot', plotId) : null;
  }

  int _write(RecordKey key, Map<String, Object?> payload) {
    final version = (_records[key]?.version ?? 0) + 1;
    _store(RemoteRecord(record: key, version: version, payload: payload));
    return version;
  }

  int _delete(RecordKey key) {
    final version = (_records[key]?.version ?? 0) + 1;
    _store(RemoteRecord(record: key, version: version));

    if (key.type == 'plot') {
      // Visits are deleted together with their plot.
      for (final record in _records.values.toList()) {
        if (record.record.type == 'visit' &&
            !record.isDeleted &&
            record.payload!['plotId'] == key.id) {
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
}
