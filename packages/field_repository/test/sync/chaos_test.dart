import 'dart:math';

import 'package:drift/native.dart';
import 'package:field_database/field_database.dart';
import 'package:field_repository/field_repository.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

/// One phone with its own database, sharing the server with the others.
final class _Device {
  new(String name, FakeSyncServer server, this._clock, int seed)
    : db = FieldDatabase(NativeDatabase.memory()) {
    var next = 0;
    String newId() => '$name-${++next}';
    plots = LocalPlotRepository(database: db, clock: _clock, newId: newId);
    visits = LocalVisitRepository(database: db, clock: _clock, newId: newId);
    photos = LocalPhotoRepository(database: db, clock: _clock, newId: newId);
    resolver = ConflictResolver(database: db, newId: newId);
    engine = SyncEngine(
      store: DriftSyncStore(
        database: db,
        clock: _clock,
        readPhoto: (name) async => files[name],
      ),
      api: server,
      clock: _clock,
      retryPolicy: RetryPolicy(random: Random(seed)),
    );
  }

  final FieldDatabase db;
  final DateTime Function() _clock;
  late final LocalPlotRepository plots;
  late final LocalVisitRepository visits;
  late final LocalPhotoRepository photos;
  late final ConflictResolver resolver;

  /// The photos folder of this device.
  final Map<String, List<int>> files = {};
  late final SyncEngine engine;

  /// Live records as `type/id → fields`, to compare with the server.
  Future<Map<String, Map<String, Object?>>> snapshot() async {
    final plotRows = await (db.select(
      db.plots,
    )..where((p) => p.deletedAt.isNull())).get();
    final visitRows = await (db.select(
      db.visits,
    )..where((v) => v.deletedAt.isNull())).get();
    final photoRows = await (db.select(
      db.photos,
    )..where((p) => p.deletedAt.isNull())).get();
    return {
      for (final p in photoRows)
        'photo/${p.id}': {'visitId': p.visitId, 'version': p.version},
      for (final p in plotRows)
        'plot/${p.id}': {
          'name': p.name,
          'areaHa': p.areaHa,
          'version': p.version,
        },
      for (final v in visitRows)
        'visit/${v.id}': {
          'plotId': v.plotId,
          'notes': v.notes,
          'version': v.version,
        },
    };
  }

  Future<bool> isSettled() async =>
      (await db.select(db.outbox).get()).isEmpty &&
      (await resolver.pending()).isEmpty;
}

Map<String, Map<String, Object?>> _serverSnapshot(FakeSyncServer server) => {
  for (final record in server.liveRecords.values)
    record.record.toString(): switch (record.record.type) {
      'plot' => {
        'name': record.payload!['name'],
        'areaHa': record.payload!['areaHa'],
        'version': record.version,
      },
      'visit' => {
        'plotId': record.payload!['plotId'],
        'notes': record.payload!['notes'],
        'version': record.version,
      },
      _ => {'visitId': record.payload!['visitId'], 'version': record.version},
    },
};

void main() {
  const boundary = [
    GeoPoint(lng: -7.93, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.03),
    GeoPoint(lng: -7.92, lat: 37.04),
  ];

  for (var seed = 1; seed <= 10; seed++) {
    test(
      'two devices end with the same data as the server (seed $seed)',
      () async {
        final random = Random(seed);
        final server = FakeSyncServer(seed: seed);
        var now = DateTime.utc(2026, 12, 29);
        DateTime clock() => now;
        final devices = [
          _Device('a', server, clock, seed),
          _Device('b', server, clock, seed + 100),
        ];
        addTearDown(() async {
          for (final device in devices) {
            await device.db.close();
          }
        });

        T pick<T>(List<T> items) => items[random.nextInt(items.length)];

        Future<void> act(_Device device) async {
          final roll = random.nextDouble();
          final plots = await device.plots.watchPlots().first;
          try {
            if (roll < 0.15 || plots.isEmpty) {
              await device.plots.createPlot(
                name: 'Plot ${random.nextInt(1000)}',
                crop: 'Orange',
                boundary: boundary,
                areaHa: random.nextInt(50) + 1,
              );
            } else if (roll < 0.30) {
              final plot = pick(plots);
              await device.plots.updatePlot(
                Plot(
                  id: plot.id,
                  name: 'Plot ${random.nextInt(1000)}',
                  crop: plot.crop,
                  boundary: plot.boundary,
                  areaHa: random.nextInt(50) + 1,
                  version: plot.version,
                  updatedAt: plot.updatedAt,
                  syncStatus: plot.syncStatus,
                ),
              );
            } else if (roll < 0.36) {
              await device.plots.deletePlot(pick(plots).id);
            } else if (roll < 0.50) {
              await device.visits.createVisit(
                plotId: pick(plots).id,
                type: VisitType.observation,
                lat: 37.035,
                lng: -7.925,
                visitedAt: now,
                notes: 'Note ${random.nextInt(1000)}',
              );
            } else if (roll < 0.60) {
              final visits = await device.visits
                  .watchVisits(pick(plots).id)
                  .first;
              if (visits.isEmpty) return;
              final visit = pick(visits);
              if (random.nextBool()) {
                await device.visits.deleteVisit(visit.id);
              } else {
                await device.visits.updateVisit(
                  Visit(
                    id: visit.id,
                    plotId: visit.plotId,
                    type: visit.type,
                    notes: 'Note ${random.nextInt(1000)}',
                    lat: visit.lat,
                    lng: visit.lng,
                    accuracyM: visit.accuracyM,
                    visitedAt: visit.visitedAt,
                    version: visit.version,
                    updatedAt: visit.updatedAt,
                    syncStatus: visit.syncStatus,
                  ),
                );
              }
            } else if (roll < 0.68) {
              final visits = await device.visits
                  .watchVisits(pick(plots).id)
                  .first;
              if (visits.isEmpty) return;
              final visit = pick(visits);
              final photos = await device.photos.watchPhotos(visit.id).first;
              if (photos.isNotEmpty && random.nextDouble() < 0.4) {
                await device.photos.deletePhoto(pick(photos).id);
              } else {
                final name = 'image-${random.nextInt(1 << 30)}.jpg';
                device.files[name] = [random.nextInt(256)];
                await device.photos.addPhoto(
                  visitId: visit.id,
                  fileName: name,
                  takenAt: now,
                );
              }
            } else if (roll < 0.74) {
              final pending = await device.resolver.pending();
              if (pending.isEmpty) return;
              final opId = pick(pending);
              if (random.nextBool()) {
                await device.resolver.keepMine(opId);
              } else {
                await device.resolver.keepTheirs(opId);
              }
            } else {
              server
                ..offline = random.nextDouble() < 0.15
                ..failureRate = random.nextDouble() < 0.3 ? 0.3 : 0;
              if (random.nextDouble() < 0.1) server.loseNextResponses();
              await device.engine.sync();
            }
            // The repositories signal a refused user action with a StateError.
            // ignore: avoid_catching_errors
          } on StateError {
            // A record in conflict cannot be deleted, and a deleted plot takes
            // no visits. The user would see a message and carry on.
          }
        }

        for (var step = 0; step < 400; step++) {
          await act(pick(devices));
          now = now.add(const Duration(minutes: 10));
        }

        // The connection comes back and both users accept the server copy.
        server
          ..offline = false
          ..failureRate = 0;
        for (var round = 0; round < 20; round++) {
          for (final device in devices) {
            // Resolving one conflict can remove others, such as those of the
            // visits of a deleted plot, so the list is read again each time.
            for (
              var pending = await device.resolver.pending();
              pending.isNotEmpty;
              pending = await device.resolver.pending()
            ) {
              await device.resolver.keepTheirs(pending.first);
            }
            await device.engine.sync();
          }
          now = now.add(const Duration(minutes: 10));
          if (await devices.first.isSettled() &&
              await devices.last.isSettled()) {
            break;
          }
        }
        // One more round so each device receives the last changes of the other.
        for (final device in devices) {
          await device.engine.sync();
        }

        final expected = _serverSnapshot(server);
        expect(expected, isNotEmpty, reason: 'the test must create some data');
        for (final device in devices) {
          expect(await device.isSettled(), isTrue);
          expect(await device.snapshot(), expected);
        }
      },
    );
  }
}
