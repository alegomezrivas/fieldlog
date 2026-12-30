import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:fieldlog/sync_issues/view/sync_issues_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// App bar button that shows how the sync is going and opens its details.
class SyncStatusButton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<SyncBloc, SyncState>(
      builder: (context, state) {
        final Widget icon;
        if (state.phase == SyncPhase.syncing) {
          icon = const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        } else if (state.needsAttention) {
          icon = Icon(Icons.sync_problem, color: scheme.error);
        } else if (state.phase != SyncPhase.idle) {
          icon = const Icon(Icons.cloud_off_outlined);
        } else if (state.outbox.pending > 0) {
          icon = Badge.count(
            count: state.outbox.pending,
            child: const Icon(Icons.cloud_upload_outlined),
          );
        } else {
          icon = const Icon(Icons.cloud_done_outlined);
        }
        return IconButton(
          tooltip: l10n.syncTitle,
          icon: icon,
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => BlocProvider.value(
              value: context.read<SyncBloc>(),
              child: const SyncDetailsSheet(),
            ),
          ),
        );
      },
    );
  }
}

/// What the sync is doing and what is waiting, with a button to sync now.
class SyncDetailsSheet extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return BlocBuilder<SyncBloc, SyncState>(
      builder: (context, state) {
        final outbox = state.outbox;
        final lastSyncedAt = state.lastSyncedAt;
        final lines = [
          switch (state.phase) {
            SyncPhase.syncing => l10n.syncSyncing,
            SyncPhase.offline => l10n.syncOffline,
            SyncPhase.error => l10n.syncError,
            SyncPhase.idle => null,
          },
          if (outbox.isEmpty) l10n.syncAllSent,
          if (outbox.pending > 0) l10n.syncPendingCount(outbox.pending),
          if (outbox.conflicts > 0) l10n.syncConflictCount(outbox.conflicts),
          if (outbox.failed > 0) l10n.syncFailedCount(outbox.failed),
          if (lastSyncedAt == null)
            l10n.syncNever
          else
            l10n.syncLastSynced(l10n.dateTime(lastSyncedAt)),
        ].nonNulls;

        return SafeArea(
          // The sheet is short on small screens.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(l10n.syncTitle, style: textTheme.titleLarge),
                for (final line in lines) Text(line),
                const SizedBox(height: 8),
                if (state.needsAttention)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                      ..pop()
                      ..push(SyncIssuesPage.route()),
                    icon: const Icon(Icons.rule),
                    label: Text(l10n.reviewChanges),
                  ),
                FilledButton.icon(
                  onPressed: state.phase == SyncPhase.syncing
                      ? null
                      : () =>
                            context.read<SyncBloc>().add(const SyncRequested()),
                  icon: const Icon(Icons.sync),
                  label: Text(l10n.syncNow),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
