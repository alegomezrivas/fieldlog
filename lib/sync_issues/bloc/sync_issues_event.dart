part of 'sync_issues_bloc.dart';

sealed class SyncIssuesEvent extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

final class SyncIssuesSubscriptionRequested extends SyncIssuesEvent {
  const new();
}

final class SyncIssueResolved extends SyncIssuesEvent {
  const new(this.opId, this.action);

  final String opId;
  final IssueAction action;

  @override
  List<Object?> get props => [opId, action];
}
