import 'package:equatable/equatable.dart';
import 'package:field_database/field_database.dart';

/// How many local changes are waiting, by what they wait for.
final class OutboxSummary extends Equatable {
  const new({this.pending = 0, this.conflicts = 0, this.failed = 0});

  /// Changes waiting to be sent, or being sent.
  final int pending;

  /// Changes the server answered with a conflict the user has to resolve.
  final int conflicts;

  /// Changes the server rejected.
  final int failed;

  /// Whether the server has every local change.
  bool get isEmpty => pending == 0 && conflicts == 0 && failed == 0;

  @override
  List<Object?> get props => [pending, conflicts, failed];
}

/// What the user interface needs to know about the outbox.
final class SyncActivity {
  new(this._database);

  final FieldDatabase _database;

  /// The current [OutboxSummary], and a new one every time the outbox
  /// changes.
  Stream<OutboxSummary> watch() => _database
      .customSelect(
        'SELECT state, COUNT(*) AS total FROM outbox GROUP BY state',
        readsFrom: {_database.outbox},
      )
      .watch()
      .map((rows) {
        final totals = {
          for (final row in rows)
            row.read<String>('state'): row.read<int>('total'),
        };
        int count(OutboxState state) => totals[state.name] ?? 0;
        return OutboxSummary(
          pending: count(OutboxState.pending) + count(OutboxState.sending),
          conflicts: count(OutboxState.conflict),
          failed: count(OutboxState.failed),
        );
      })
      .distinct();
}
