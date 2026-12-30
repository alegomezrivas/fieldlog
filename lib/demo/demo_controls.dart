import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart' show GeoPoint;
import 'package:fieldlog/demo/demo_sync_server.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:sync_engine/sync_engine.dart';

/// How the demo server behaves.
final class DemoSettings extends Equatable {
  const new({
    this.offline = false,
    this.failureRate = 0,
    this.latency = const Duration(milliseconds: 400),
  });

  final bool offline;

  /// Share of requests, from 0 to 1, answered with a 500 error.
  final double failureRate;
  final Duration latency;

  DemoSettings copyWith({
    bool? offline,
    double? failureRate,
    Duration? latency,
  }) => DemoSettings(
    offline: offline ?? this.offline,
    failureRate: failureRate ?? this.failureRate,
    latency: latency ?? this.latency,
  );

  @override
  List<Object?> get props => [offline, failureRate, latency];
}

/// Switches that make the demo server fail, and changes made as if from
/// another device, to show what the sync does.
abstract interface class DemoControls {
  DemoSettings get settings;
  set settings(DemoSettings settings);

  /// Records that exist on the server, and requests it received.
  ({int records, int requests}) get stats;

  /// The server applies the next change but its answer is lost.
  void loseNextAnswer();

  /// The server refuses the next change.
  void rejectNextChange();

  /// Renames a plot. Returns its old name, or null if there are no plots.
  Future<String?> renamePlotElsewhere();

  /// Deletes a plot and its visits. Returns its name, or null if there are
  /// no plots.
  Future<String?> deletePlotElsewhere();

  /// Adds a visit to a plot. Returns the name of the plot, or null if there
  /// are no plots.
  Future<String?> addVisitElsewhere();
}

final class DemoServerControls implements DemoControls {
  new(this._demo, {Random? random, this._clock = DateTime.now})
    : _random = random ?? Random();

  final DemoSyncServer _demo;
  final Random _random;
  final DateTime Function() _clock;

  @override
  DemoSettings get settings => DemoSettings(
    offline: _demo.server.offline,
    failureRate: _demo.server.failureRate,
    latency: _demo.server.latency,
  );

  @override
  set settings(DemoSettings settings) => _demo.server
    ..offline = settings.offline
    ..failureRate = settings.failureRate
    ..latency = settings.latency;

  @override
  ({int records, int requests}) get stats => (
    records: _demo.server.liveRecords.length,
    requests: _demo.server.requests,
  );

  @override
  void loseNextAnswer() => _demo.server.loseNextResponses();

  @override
  void rejectNextChange() =>
      _demo.server.rejectNext('Refused by the demo panel');

  @override
  Future<String?> renamePlotElsewhere() async {
    final plot = _randomPlot();
    if (plot == null) return null;
    final payload = plot.payload!;
    final name = payload['name']! as String;
    _demo.server.editFromOtherDevice(plot.record, {
      ...payload,
      'name': '$name (${_random.nextInt(90) + 10})',
      'updatedAt': _now(),
    });
    await _demo.persist();
    return name;
  }

  @override
  Future<String?> deletePlotElsewhere() async {
    final plot = _randomPlot();
    if (plot == null) return null;
    _demo.server.deleteFromOtherDevice(plot.record);
    await _demo.persist();
    return plot.payload!['name']! as String;
  }

  @override
  Future<String?> addVisitElsewhere() async {
    final plot = _randomPlot();
    if (plot == null) return null;
    final payload = plot.payload!;
    final center = centerOf([
      for (final point
          in (payload['boundary']! as List<Object?>).cast<List<Object?>>())
        GeoPoint(
          lng: (point[0]! as num).toDouble(),
          lat: (point[1]! as num).toDouble(),
        ),
    ]);
    final id = 'elsewhere-${_clock().microsecondsSinceEpoch}';
    _demo.server.editFromOtherDevice(RecordKey('visit', id), {
      'id': id,
      'plotId': plot.record.id,
      'type': 'observation',
      'notes': 'Added from another device',
      'lat': center.lat,
      'lng': center.lng,
      'accuracyM': null,
      'visitedAt': _now(),
      'updatedAt': _now(),
    });
    await _demo.persist();
    return payload['name']! as String;
  }

  RemoteRecord? _randomPlot() {
    final plots = [
      for (final record in _demo.server.liveRecords.values)
        if (record.record.type == 'plot') record,
    ];
    return plots.isEmpty ? null : plots[_random.nextInt(plots.length)];
  }

  String _now() => _clock().toUtc().toIso8601String();
}
