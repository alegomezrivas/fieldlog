import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/sync_issues/bloc/sync_issues_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sync_engine/sync_engine.dart';

/// The conflicts and rejected changes, each with the choices it allows.
class SyncIssuesPage extends StatelessWidget {
  const new({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SyncIssuesPage());

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          SyncIssuesBloc(actions: context.read<SyncIssueActions>())
            ..add(const SyncIssuesSubscriptionRequested()),
      child: const SyncIssuesView(),
    );
  }
}

class SyncIssuesView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.issuesTitle)),
      body: BlocConsumer<SyncIssuesBloc, SyncIssuesState>(
        listenWhen: (previous, current) => current.failed && !previous.failed,
        listener: (context, state) => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.issueActionError))),
        builder: (context, state) {
          if (state.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.issues.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l10n.issuesEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: state.issues.length,
            itemBuilder: (context, index) => _IssueCard(
              key: ValueKey(state.issues[index].opId),
              issue: state.issues[index],
            ),
          );
        },
      ),
    );
  }
}

class _IssueCard extends StatelessWidget {
  const new({required this.issue, super.key});

  final SyncIssue issue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final remote = issue.remote;
    final conflict = issue.kind == SyncIssueKind.conflict;

    final explanation = conflict
        ? (remote == null
              ? l10n.issueDeletedElsewhere
              : l10n.issueChangedElsewhere)
        : l10n.issueRejected(issue.error ?? '');

    void resolve(IssueAction action) => context.read<SyncIssuesBloc>().add(
      SyncIssueResolved(issue.opId, action),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(_title(l10n), style: theme.textTheme.titleMedium),
            Text(explanation, style: TextStyle(color: theme.colorScheme.error)),
            if (conflict) _Comparison(issue: issue),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                if (conflict) ...[
                  OutlinedButton(
                    onPressed: () => resolve(IssueAction.keepTheirs),
                    child: Text(l10n.keepTheirs),
                  ),
                  FilledButton(
                    onPressed: () => resolve(IssueAction.keepMine),
                    child: Text(l10n.keepMine),
                  ),
                ] else ...[
                  if (issue.canDiscard)
                    OutlinedButton(
                      onPressed: () => resolve(IssueAction.discard),
                      child: Text(l10n.discardChange),
                    ),
                  FilledButton(
                    onPressed: () => resolve(IssueAction.retry),
                    child: Text(l10n.retryChange),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "Plot · North field", using whichever copy has the data.
  String _title(AppLocalizations l10n) {
    final data = issue.change == ChangeKind.delete
        ? (issue.remote ?? issue.local)
        : issue.local;
    final (type, name) = switch (issue.record.type) {
      'plot' => (l10n.issuePlot, data['name'] as String?),
      'visit' => (l10n.issueVisit, _date(l10n, data['visitedAt'])),
      _ => (l10n.issuePhoto, _date(l10n, data['takenAt'])),
    };
    return name == null ? type : '$type · $name';
  }
}

/// The fields of both copies, side by side.
class _Comparison extends StatelessWidget {
  const new({required this.issue});

  final SyncIssue issue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bold = Theme.of(context).textTheme.labelLarge;
    final mine = issue.change == ChangeKind.delete ? null : issue.local;
    final theirs = issue.remote;
    final fields = _fields(l10n);
    if (fields.isEmpty) return const SizedBox.shrink();

    String show(Map<String, Object?>? data, _Field field) =>
        data == null ? l10n.issueDeleted : field.read(data);

    return Table(
      columnWidths: const {0: IntrinsicColumnWidth()},
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            _Cell(l10n.issueMine, style: bold),
            _Cell(l10n.issueTheirs, style: bold),
          ],
        ),
        for (final field in fields)
          TableRow(
            children: [
              _Cell(field.label, style: bold),
              _Cell(show(mine, field)),
              _Cell(show(theirs, field)),
            ],
          ),
      ],
    );
  }

  List<_Field> _fields(AppLocalizations l10n) => switch (issue.record.type) {
    'plot' => [
      _Field(l10n.plotNameLabel, (d) => '${d['name'] ?? ''}'),
      _Field(l10n.plotCropLabel, (d) => '${d['crop'] ?? ''}'),
      _Field(
        l10n.plotAreaLabel,
        (d) => d['areaHa'] is num
            ? l10n.areaValue(l10n.area((d['areaHa']! as num).toDouble()))
            : '',
      ),
    ],
    'visit' => [
      _Field(l10n.visitTypeLabel, (d) {
        final type = VisitType.values.asNameMap()[d['type']];
        return type == null ? '' : l10n.visitType(type);
      }),
      _Field(l10n.visitNotesLabel, (d) => '${d['notes'] ?? ''}'),
      _Field(l10n.visitDateLabel, (d) => _date(l10n, d['visitedAt']) ?? ''),
    ],
    _ => const [],
  };
}

final class _Field {
  const new(this.label, this.read);

  final String label;
  final String Function(Map<String, Object?> data) read;
}

class _Cell extends StatelessWidget {
  const new(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 12, bottom: 4),
    child: Text(text, style: style),
  );
}

String? _date(AppLocalizations l10n, Object? value) {
  final date = value is String ? DateTime.tryParse(value) : null;
  return date == null ? null : l10n.dateTime(date);
}
