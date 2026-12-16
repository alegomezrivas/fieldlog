# FieldLog

Flutter app for recording visits to farm plots that keeps working without a connection.

**Status:** work in progress. The app currently shows a map of the Faro area (Portugal) stored on the phone. Plots, visits and sync come next.

## Planned scope

- Draw plots on an offline map and calculate their area.
- Record visits with type, note, position and photo.
- Queue every change locally and sync it when the connection returns.
- Compare and resolve conflicts with the server version.

All plots and visits will be fictional, and the server is simulated inside the app.

## Structure

| Path | Responsibility |
|---|---|
| `lib/` | Screens, Blocs and Cubits |
| `packages/field_repository` | Domain models and rules |
| `packages/field_database` | Local SQLite storage |
| `packages/sync_engine` | Outbox, retries and conflicts, in pure Dart |

The interface reads only from the local database. The network is isolated behind `sync_engine`.

## Run

Requires the Flutter version in [`.fvmrc`](.fvmrc).

```bash
flutter pub get
flutter run
flutter test
```

To cut the map again, install the [pmtiles CLI](https://docs.protomaps.com/pmtiles/cli) and run `tool/extract_map.sh`. To regenerate its style, run `npm ci && npm run build` in `tool/map_style`.

## Credits

- Map data: [Protomaps](https://protomaps.com) © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, ODbL.
- Map fonts: Noto Sans, [SIL Open Font License](assets/map/glyphs/OFL.txt).
- Map rendering: [MapLibre](https://maplibre.org).
