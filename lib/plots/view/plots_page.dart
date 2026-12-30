import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/demo/view/demo_page.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/map/sync_status_colors.dart';
import 'package:fieldlog/plot_detail/view/plot_detail_page.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:fieldlog/plots/bloc/plots_bloc.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:fieldlog/sync/view/sync_status_button.dart';
import 'package:fieldlog/sync_issues/view/sync_issues_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Home screen: every plot, on the map or as a list.
class PlotsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          PlotsBloc(repository: context.read<PlotRepository>())
            ..add(const PlotsSubscriptionRequested()),
      child: const PlotsView(),
    );
  }
}

class PlotsView extends StatefulWidget {
  const new({super.key});

  @override
  State<PlotsView> createState() => _PlotsViewState();
}

class _PlotsViewState extends State<PlotsView> {
  bool _showList = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.plotsTitle),
        actions: [
          IconButton(
            tooltip: _showList ? l10n.showMap : l10n.showList,
            icon: Icon(_showList ? Icons.map_outlined : Icons.list),
            onPressed: () => setState(() => _showList = !_showList),
          ),
          const SyncStatusButton(),
          PopupMenuButton<Route<void> Function()>(
            tooltip: l10n.moreOptions,
            onSelected: (route) => Navigator.of(context).push(route()),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: SyncIssuesPage.route,
                child: Text(l10n.reviewChanges),
              ),
              PopupMenuItem(value: DemoPage.route, child: Text(l10n.demoTitle)),
            ],
          ),
        ],
      ),
      body: BlocBuilder<PlotsBloc, PlotsState>(
        builder: (context, state) {
          if (state.status == PlotsStatus.failure) {
            return _Failure(
              onRetry: () => context.read<PlotsBloc>().add(
                const PlotsSubscriptionRequested(),
              ),
            );
          }
          if (_showList) return _PlotList(state: state);
          return FieldMap(
            plots: [for (final plot in state.plots) MapPlot.of(plot)],
            onPlotTap: (id) => _openPlot(context, id),
          );
        },
      ),
      // In the middle, so the map attribution stays visible.
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(PlotFormPage.route()),
        icon: const Icon(Icons.add),
        label: Text(l10n.newPlot),
      ),
    );
  }
}

void _openPlot(BuildContext context, String id) =>
    Navigator.of(context).push(PlotDetailPage.route(id));

class _PlotList extends StatelessWidget {
  const new({required this.state});

  final PlotsState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.status == PlotsStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: () => context.read<SyncBloc>().syncNow(),
      child: state.plots.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(32),
              children: [Text(l10n.plotsEmpty, textAlign: TextAlign.center)],
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: state.plots.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final plot = state.plots[index];
                return ListTile(
                  leading: SyncStatusIcon(status: plot.syncStatus),
                  title: Text(plot.name),
                  subtitle: Text(
                    l10n.plotSubtitle(plot.crop, l10n.area(plot.areaHa)),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openPlot(context, plot.id),
                );
              },
            ),
    );
  }
}

/// A dot in the color of a sync status, with its name as tooltip.
class SyncStatusIcon extends StatelessWidget {
  const new({required this.status, super.key});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final color = status.color(Theme.of(context).colorScheme);
    return Tooltip(
      message: context.l10n.syncStatus(status),
      child: Icon(switch (status) {
        SyncStatus.synced => Icons.check_circle_outline,
        SyncStatus.pending => Icons.schedule,
        SyncStatus.conflict || SyncStatus.failed => Icons.error_outline,
      }, color: color),
    );
  }
}

class _Failure extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(l10n.plotsError),
          FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
