# Sync engine

FieldLog works offline first. Every change is saved locally together with an
operation in the outbox (see [field_repository.md](field_repository.md)). The
sync engine sends those operations to the server and brings back the changes
made on other devices.

## Packages

| Package | Role |
| --- | --- |
| `sync_engine` | Pure Dart. The `SyncEngine`, the `SyncStore` and `SyncApi` interfaces, the `RetryPolicy` and, in `testing.dart`, a `FakeSyncServer` with fault injection. |
| `field_repository` | `DriftSyncStore` (the `SyncStore` on top of the Drift database) and `ConflictResolver`. |

## One round: `SyncEngine.sync()`

Only one round runs at a time. A call made during a round gets the same result.

1. **Recover.** Operations left as `sending` by a closed app go back to
   `pending`. Their attempt was already counted, so the server may have applied
   them: they keep their id and the server answers again with the same result.
2. **Send**, in the order the changes were made:
   - A record waits while one of its operations is in conflict, failed, or
     waiting for its next attempt. A visit also waits for the create of its plot.
   - The attempt is stored before the request, together with the latest payload.
   - `Accepted`: the operation is removed and the record takes the new version.
     The next operations of the record are rebased on that version.
   - `Conflict` or `Rejected`: the operation waits for the user and the round
     stops sending, but it still receives.
   - No connection or a server error: the operation waits a random time between
     0 and `2 s × 2^(attempts − 1)`, at most 5 minutes, and the round stops
     without receiving. There is no attempt limit.
3. **Receive** pages of changes after the stored cursor. Each page and the new
   cursor are stored in one transaction, so a page is applied whole or not at all.
   - Older or equal versions are ignored.
   - A change to a record with local operations is not applied: local changes
     go first and the server detects any conflict through the version. The
     newest such change is kept in `deferred_changes` and applied once the local
     operations are gone, unless the local copy is already as new.

## Conflicts

`ConflictResolver.pending()` lists them. For each one the user chooses:

- `keepMine`: the operation is sent again on top of the server version, with a
  new id. If the server deleted the record, it comes back as a new one.
- `keepTheirs`: the local operations of the record are dropped and the server
  copy is stored, or the newer deferred change if one arrived meanwhile. A plot
  that comes back also brings back the visits its local delete had hidden.

## Tests

- `sync_engine/test`: the engine against an in-memory store, the fake server and
  the retry policy.
- `field_repository/test/sync`: the Drift store, full flows with the engine
  and the fake server (offline, edits during a send, a closed app, server errors,
  conflicts) and a chaos test: two devices make hundreds of random changes
  through an unreliable server, then must end with exactly the server's data.

CI fails if line coverage of either package drops below 90%
(`tool/check_coverage.sh`).

## In the app

- `DemoSyncServer` (`lib/demo`) is the server of the demo: a `FakeSyncServer`
  saved to a JSON file after every request, so its data survives a restart.
  On the first launch it holds four made-up plots around Faro. It implements
  `SyncApi`, so a real server only has to replace it in `main.dart`.
- `SyncBloc` (`lib/sync`) runs a round when the app starts, every 30 seconds,
  when the app comes back to the foreground, when a new local change is saved
  and when the user pulls the list down or taps "Sync now". Rounds never
  overlap; a request during a round starts one more when it ends.
- `SyncActivity` (`field_repository`) counts the waiting changes for the
  status button in the app bar.

## Photos

- A photo is a record of type `photo` that belongs to a visit. Photos never
  change: there are creates and deletes only.
- Before the engine sends the create of a photo, it asks the store for its
  file (`SyncStore.attachmentOf`), uploads it (`SyncApi.upload`) and stores the
  address it gets (`markUploaded`). Only then the record goes out, so the server
  never holds a photo without its image. A failed upload is retried like any
  other request.
- Photos from the server arrive without a file. `PhotoImages` downloads the
  image the first time it is shown and keeps it in the photos folder.
- In the app, images are compressed with `flutter_image_compress` to 1600 px
  before they are stored. Files that no photo uses any more are deleted when
  the app starts.
- Schema version 2 adds `version`, `taken_at` and `deleted_at` to `photos`
  (`packages/field_database`, migration tested with `drift_dev`).

## Changes that need the user

`SyncIssues` lists conflicts and rejected changes. In the app, "Changes to
review" shows both copies of a conflict side by side, with "Keep mine" and
"Use the server's". A rejected change can be sent again; a rejected create or
delete can also be discarded. A rejected update cannot: the server copy it was
based on is not stored on the device, so the user edits the record instead.

## Demo panel

From the menu of the home screen. It switches the demo server off, adds 500
errors and delay, loses the answer to the next change or rejects it, and acts
as another device that renames or deletes a plot or adds a visit.
