# field_repository: rules

`field_repository` is the only place that writes plots and visits. It guarantees one thing: **a record and its outbox operation are stored in the same transaction, or neither is.**

## Public API

```dart
abstract interface class PlotRepository {
  /// Plots that are not deleted, with their sync status.
  Stream<List<Plot>> watchPlots();
  Future<Plot> createPlot({
    required String name,
    required String crop,
    required List<GeoPoint> boundary,
    required double areaHa,
  });
  Future<void> updatePlot(Plot plot);
  Future<void> deletePlot(String id);
}
```

`VisitRepository` follows the same shape, with `watchVisits(String plotId)`. A visit can only be created in a plot that exists and is not deleted, and it cannot move to another plot.

Both repositories apply the outbox rules through `OutboxWriter`, which is internal to the package.

- `Plot` and `Visit` are domain models: no Drift class leaves this package.
- Each model has a `syncStatus`: `synced`, `pending`, `conflict` or `failed`. It is calculated from the outbox and never stored. `sending` is shown as `pending`.
- The clock and the UUID generator are injected, so tests can control them.

## What to write in the outbox

`attempts == 0` guarantees that the server has never seen an operation. Only then can it be changed or removed. After the first attempt the server may have applied it even if the answer was lost, and it would ignore a second operation with the same `opId`.

This table applies to the **last** operation of the record:

| Last operation | Editing the record | Deleting the record |
|---|---|---|
| None | Add `update` | Add `delete` |
| `create`, 0 attempts | Replace its payload | Remove the operation and the row |
| `update`, 0 attempts | Replace its payload | Turn it into `delete` |
| 1 or more attempts, `pending` or `sending` | Add `update` | Add `delete` |
| `conflict` | Replace its payload, keep `conflict` | Reject until it is resolved |
| `failed` | Replace payload and `opId`, back to `pending` with 0 attempts | Turn it into `delete` with a new `opId`, or remove the row if it was never synced |

A new operation takes `baseVersion` from the current `version` of the record. When a previous operation is still waiting, `sync_engine` updates that value after the previous one is accepted.

## Deleting a plot

A record was never synced when its `version` is 0 and none of its operations may have reached the server (every one has 0 attempts, or was rejected as `failed`). Such a plot is removed with its visits, photos and operations.

Otherwise the plot and its visits get `deletedAt`. Visits that the server has never seen are removed with their operations. The server deletes the rest with the plot, so no operation is added for them.

## Required tests

- Creating a plot adds one `create` operation, and an error in either write leaves nothing behind.
- Two edits without a connection leave a single operation with the latest data.
- Creating and deleting a plot that was never sent leaves the outbox empty.
- Editing a plot whose operation is `sending` adds a second operation and keeps the first one intact.
- Editing a plot after a lost answer (`pending`, 1 attempt) adds a second operation.
- Deleting a plot removes its unsent visits and adds a single `delete`.
- `watchPlots` emits again when only the outbox changes.
