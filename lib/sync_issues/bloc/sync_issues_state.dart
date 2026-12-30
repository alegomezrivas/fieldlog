part of 'sync_issues_bloc.dart';

final class SyncIssuesState extends Equatable {
  const new({this.loading = true, this.issues = const [], this.failed = false});

  final bool loading;
  final List<SyncIssue> issues;

  /// True for one state after a choice could not be applied.
  final bool failed;

  SyncIssuesState copyWith({
    bool? loading,
    List<SyncIssue>? issues,
    bool? failed,
  }) => SyncIssuesState(
    loading: loading ?? this.loading,
    issues: issues ?? this.issues,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [loading, issues, failed];
}
