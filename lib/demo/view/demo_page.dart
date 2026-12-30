import 'package:fieldlog/demo/cubit/demo_cubit.dart';
import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Makes the server of the demo fail, or change data as another device
/// would, to see how the app copes.
class DemoPage extends StatelessWidget {
  const new({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const DemoPage());

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => DemoCubit(controls: context.read<DemoControls>()),
      child: const DemoView(),
    );
  }
}

class DemoView extends StatelessWidget {
  const new({super.key});

  static const failureRates = [0.0, 0.3, 0.6, 1.0];
  static const latencies = [
    Duration(milliseconds: 400),
    Duration(seconds: 2),
    Duration(seconds: 5),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<DemoCubit>();
    final textTheme = Theme.of(context).textTheme;

    return MultiBlocListener(
      listeners: [
        BlocListener<DemoCubit, DemoState>(
          listenWhen: (_, current) => current.event != null,
          listener: (context, state) {
            final event = state.event;
            final message = switch (event) {
              DemoArmed() => l10n.demoArmed,
              DemoNoPlots() => l10n.demoNoPlots,
              DemoPlotRenamed(:final plotName) => l10n.demoRenamed(plotName),
              DemoPlotDeleted(:final plotName) => l10n.demoDeleted(plotName),
              DemoVisitAdded(:final plotName) => l10n.demoVisitAdded(plotName),
              null => null,
            };
            if (message == null) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(message)));
            // A change made elsewhere reaches this device with a sync.
            if (event is! DemoArmed) {
              context.read<SyncBloc>().add(const SyncRequested());
            }
          },
        ),
        // The counters change with every request of a sync.
        BlocListener<SyncBloc, SyncState>(
          listenWhen: (previous, current) => previous.phase != current.phase,
          listener: (context, _) => cubit.refresh(),
        ),
      ],
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.demoTitle)),
        body: BlocBuilder<DemoCubit, DemoState>(
          builder: (context, state) {
            final settings = state.settings;
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.demoIntro),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    l10n.demoStats(state.stats.records, state.stats.requests),
                    style: textTheme.bodySmall,
                  ),
                ),
                _Header(l10n.demoNetwork),
                SwitchListTile(
                  title: Text(l10n.demoOffline),
                  subtitle: Text(l10n.demoOfflineHint),
                  value: settings.offline,
                  onChanged: (offline) {
                    cubit.offlineChanged(offline);
                    if (!offline) {
                      context.read<SyncBloc>().add(const SyncRequested());
                    }
                  },
                ),
                ListTile(
                  title: Text(l10n.demoFailureRate),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SegmentedButton<double>(
                      segments: [
                        for (final rate in failureRates)
                          ButtonSegment(
                            value: rate,
                            label: Text('${(rate * 100).round()} %'),
                          ),
                      ],
                      selected: {settings.failureRate},
                      onSelectionChanged: (selection) =>
                          cubit.failureRateChanged(selection.single),
                    ),
                  ),
                ),
                ListTile(
                  title: Text(l10n.demoLatency),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SegmentedButton<Duration>(
                      segments: [
                        for (final latency in latencies)
                          ButtonSegment(
                            value: latency,
                            label: Text(
                              l10n.demoSeconds(latency.inMilliseconds / 1000),
                            ),
                          ),
                      ],
                      selected: {settings.latency},
                      onSelectionChanged: (selection) =>
                          cubit.latencyChanged(selection.single),
                    ),
                  ),
                ),
                _Header(l10n.demoNextChange),
                ListTile(
                  leading: const Icon(Icons.call_missed_outgoing),
                  title: Text(l10n.demoLoseAnswer),
                  subtitle: Text(l10n.demoLoseAnswerHint),
                  onTap: cubit.loseNextAnswer,
                ),
                ListTile(
                  leading: const Icon(Icons.block),
                  title: Text(l10n.demoReject),
                  subtitle: Text(l10n.demoRejectHint),
                  onTap: cubit.rejectNextChange,
                ),
                _Header(l10n.demoOtherDevice),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(l10n.demoRenamePlot),
                  subtitle: Text(l10n.demoRenamePlotHint),
                  onTap: cubit.renamePlot,
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: Text(l10n.demoDeletePlot),
                  onTap: cubit.deletePlot,
                ),
                ListTile(
                  leading: const Icon(Icons.add_location_alt_outlined),
                  title: Text(l10n.demoAddVisit),
                  onTap: cubit.addVisit,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
