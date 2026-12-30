# FieldLog

[![CI](https://github.com/alegomezrivas/fieldlog/actions/workflows/ci.yml/badge.svg)](https://github.com/alegomezrivas/fieldlog/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/alegomezrivas/fieldlog)](https://github.com/alegomezrivas/fieldlog/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

A Flutter app for recording visits to farm plots that keeps working without a
connection. Every change is saved on the phone first and reaches the server
when it can, with retries, conflict detection and a screen to resolve them.

It is a portfolio project: the plots around Faro (Portugal) are made up, and
the server is simulated inside the app, so it runs with no account or network.

<p align="center">
  <img src="docs/images/tour.gif" width="300" alt="Tour of the app: map, plot list, plot detail, visit, new plot, sync status, conflict and demo panel">
</p>

**[Download the APK](https://github.com/alegomezrivas/fieldlog/releases/latest)** for Android.

## What it does

- **Offline map.** The map of the area ships with the app as vector tiles
  (PMTiles), with its fonts and icons. Nothing is downloaded at runtime.
- **Plots.** Draw a plot by tapping its corners on the map. Its area is
  calculated on the device.
- **Visits.** Record observations, irrigation, treatments and harvests with a
  GPS position, notes and photos. A position outside the plot is flagged.
- **Sync.** Changes wait in an outbox and go out in order. Failures are retried
  with exponential backoff; a lost answer never duplicates a change.
- **Conflicts.** When another device changed the same record, both copies are
  shown side by side, field by field, and the user picks one.
- **Demo panel.** Turn the server off, add 500 errors and delay, lose or reject
  the next change, or act as another device, and watch how the app copes.
- English and Spanish.

## Screenshots

| Offline map | Plots | Plot | Visit |
|---|---|---|---|
| ![Map](docs/images/01_map.png) | ![Plot list](docs/images/02_list.png) | ![Plot detail](docs/images/03_plot_detail.png) | ![Visit](docs/images/04_visit.png) |

| New plot | Sync status | Conflict | Demo panel |
|---|---|---|---|
| ![New plot](docs/images/05_new_plot.png) | ![Sync status](docs/images/06_sync_status.png) | ![Conflict](docs/images/07_conflict.png) | ![Demo panel](docs/images/08_demo_panel.png) |

The screenshots are taken by CI on an Android emulator
([`screenshots.yml`](.github/workflows/screenshots.yml)), so they always show
the current app.

## Architecture

```mermaid
flowchart LR
  subgraph app[lib: Flutter app]
    UI[Screens] --> B[Blocs and Cubits]
  end
  B --> R[field_repository<br/>models and rules]
  R --> D[(field_database<br/>SQLite with Drift)]
  S[sync_engine<br/>pure Dart] --> API[SyncApi]
  R -. DriftSyncStore .-> S
  API --> Demo[Demo server<br/>in the app]
```

| Package | Responsibility |
|---|---|
| `lib/` | Screens, Blocs and Cubits, and the wiring in `bootstrap.dart` |
| [`packages/field_repository`](docs/field_repository.md) | Domain models, rules and the outbox writer |
| `packages/field_database` | SQLite schema with Drift, with tested migrations |
| `packages/sync_engine` | Sending, retries, receiving and conflicts, in pure Dart |

The screens read only from the local database, so they never wait for the
network. The server sits behind the `SyncApi` interface: replacing the demo
server with a real one is a change in `bootstrap.dart`.

### How sync works

1. Saving a plot, visit or photo writes the record and an operation in the
   outbox, in one transaction.
2. The `SyncEngine` sends operations in order. Each attempt is counted before
   the request, so after a crash the app knows the server may already have the
   change and sends it again with the same id. The server applies an id once.
3. Temporary failures wait a random time up to `2 s × 2^attempt`, at most
   5 minutes. A photo is sent only after its image is uploaded.
4. Changes from other devices arrive by pages after a cursor. A page and its
   cursor are stored together, so a page is applied whole or not at all.
5. Local changes go first. A change from the server to a record with local
   changes is kept aside; the server reports a conflict through the version.

Details and edge cases: [`docs/sync.md`](docs/sync.md).

## Testing

```bash
fvm flutter test                                   # app: Blocs, Cubits and screens
cd packages/sync_engine && fvm dart test           # engine against a fake server
cd packages/field_repository && fvm dart test      # repositories, store and flows
cd packages/field_database && fvm dart test        # schema and migrations
```

- **Chaos test.** Two devices make 400 random changes each to plots, visits and
  photos through a server that drops connections, fails and loses answers.
  At the end both must hold exactly the server's data. It runs with 10 seeds.
  It found two real bugs while the engine was written.
- **Coverage.** CI fails below 90% line coverage in `sync_engine` and
  `field_repository`.
- **Migrations.** Every schema version is checked against the one before it,
  with data.

## Run

Requires the Flutter version in [`.fvmrc`](.fvmrc), for example with
[FVM](https://fvm.app).

```bash
fvm flutter pub get
fvm flutter run
```

To take the screenshots on your own emulator or phone, run
`tool/screenshots.sh` (needs `adb`, ImageMagick and ffmpeg).

To cut the map again, install the
[pmtiles CLI](https://docs.protomaps.com/pmtiles/cli) and run
`tool/extract_map.sh`. To regenerate its style, run `npm ci && npm run build`
in `tool/map_style`.

Releases are built and signed by CI when a version tag is pushed:
[`docs/releasing.md`](docs/releasing.md).

## Stack

Flutter, Dart, flutter_bloc, Drift (SQLite), MapLibre, Equatable, geolocator,
image_picker, flutter_image_compress, mocktail, bloc_test, GitHub Actions.

## Credits

- Map data: [Protomaps](https://protomaps.com) © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, ODbL.
- Map fonts: Noto Sans, [SIL Open Font License](assets/map/glyphs/OFL.txt).
- Map rendering: [MapLibre](https://maplibre.org).

## License

[Apache 2.0](LICENSE)
