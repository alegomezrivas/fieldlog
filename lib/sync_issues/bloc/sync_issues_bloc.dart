import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';

part 'sync_issues_event.dart';
part 'sync_issues_state.dart';

/// What the screen can do with the changes that need the user.
///
/// In the app it calls `ConflictResolver` and `SyncIssues`.
abstract interface class SyncIssueActions {
  Stream<List<SyncIssue>> watch();
  Future<void> keepMine(String opId);
  Future<void> keepTheirs(String opId);
  Future<void> retry(String opId);
  Future<void> discard(String opId);
}

final class RepositoryIssueActions implements SyncIssueActions {
  const new(this._resolver, this._issues);

  final ConflictResolver _resolver;
  final SyncIssues _issues;

  @override
  Stream<List<SyncIssue>> watch() => _issues.watch();

  @override
  Future<void> keepMine(String opId) => _resolver.keepMine(opId);

  @override
  Future<void> keepTheirs(String opId) => _resolver.keepTheirs(opId);

  @override
  Future<void> retry(String opId) => _issues.retry(opId);

  @override
  Future<void> discard(String opId) => _issues.discard(opId);
}

enum IssueAction { keepMine, keepTheirs, retry, discard }

/// Lists the conflicts and rejected changes and applies what the user picks.
///
/// Choices that queue a change, like keeping the local data, make the
/// `SyncBloc` send it on its own, because it watches the outbox.
class SyncIssuesBloc extends Bloc<SyncIssuesEvent, SyncIssuesState> {
  new({required this._actions}) : super(const SyncIssuesState()) {
    on<SyncIssuesSubscriptionRequested>(_onSubscriptionRequested);
    on<SyncIssueResolved>(_onResolved);
  }

  final SyncIssueActions _actions;

  Future<void> _onSubscriptionRequested(
    SyncIssuesSubscriptionRequested event,
    Emitter<SyncIssuesState> emit,
  ) => emit.forEach<List<SyncIssue>>(
    _actions.watch(),
    onData: (issues) => state.copyWith(loading: false, issues: issues),
  );

  Future<void> _onResolved(
    SyncIssueResolved event,
    Emitter<SyncIssuesState> emit,
  ) async {
    try {
      await switch (event.action) {
        IssueAction.keepMine => _actions.keepMine(event.opId),
        IssueAction.keepTheirs => _actions.keepTheirs(event.opId),
        IssueAction.retry => _actions.retry(event.opId),
        IssueAction.discard => _actions.discard(event.opId),
      };
    } on Object catch (error, stackTrace) {
      // The issue may have changed meanwhile, for example after a sync.
      addError(error, stackTrace);
      emit(state.copyWith(failed: true));
      emit(state.copyWith(failed: false));
    }
  }
}
