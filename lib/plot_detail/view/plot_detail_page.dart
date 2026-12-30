import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/plot_detail/bloc/plot_detail_bloc.dart';
import 'package:fieldlog/plot_form/view/plot_form_page.dart';
import 'package:fieldlog/plots/view/plots_page.dart';
import 'package:fieldlog/visit_form/view/visit_form_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class PlotDetailPage extends StatelessWidget {
  const new({required this.plotId, super.key});

  final String plotId;

  static Route<void> route(String plotId) =>
      MaterialPageRoute(builder: (_) => PlotDetailPage(plotId: plotId));

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PlotDetailBloc(
        plotId: plotId,
        plots: context.read<PlotRepository>(),
        visits: context.read<VisitRepository>(),
      )..add(const PlotDetailSubscriptionRequested()),
      child: const PlotDetailView(),
    );
  }
}

class PlotDetailView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<PlotDetailBloc, PlotDetailState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.deleteBlocked != current.deleteBlocked,
      listener: (context, state) {
        if (state.status == PlotDetailStatus.gone) {
          // Only when this screen is on top; otherwise it says the plot is
          // gone when the user comes back to it.
          if (ModalRoute.of(context)?.isCurrent ?? false) {
            Navigator.of(context).pop();
          }
        } else if (state.deleteBlocked) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(l10n.deletePlotConflict)));
        }
      },
      builder: (context, state) {
        final plot = state.plot;
        if (plot == null || state.status == PlotDetailStatus.gone) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: state.status == PlotDetailStatus.gone
                  ? Text(l10n.plotGone)
                  : const CircularProgressIndicator(),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(plot.name),
            actions: [
              IconButton(
                tooltip: l10n.editPlot,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () =>
                    Navigator.of(context).push(PlotFormPage.route(plot)),
              ),
              IconButton(
                tooltip: l10n.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirmDelete(context, plot),
              ),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 220,
                  child: FieldMap(
                    center: centerOf(plot.boundary),
                    zoom: 15,
                    plots: [MapPlot.of(plot)],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _Summary(plot: plot)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    l10n.visitsTitle(state.visits.length),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              if (state.visits.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.visitsEmpty),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: state.visits.length,
                  itemBuilder: (context, index) =>
                      _VisitTile(plot: plot, visit: state.visits[index]),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 88)),
            ],
          ),
          // In the middle, so the map attribution stays visible.
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () =>
                Navigator.of(context).push(VisitFormPage.route(plot: plot)),
            icon: const Icon(Icons.add_location_alt_outlined),
            label: Text(l10n.newVisit),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, Plot plot) async {
    final l10n = context.l10n;
    final bloc = context.read<PlotDetailBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deletePlotTitle(plot.name)),
        content: Text(l10n.deletePlotMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed ?? false) bloc.add(const PlotDetailDeleteRequested());
  }
}

class _Summary extends StatelessWidget {
  const new({required this.plot});

  final Plot plot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      title: Text(l10n.plotSubtitle(plot.crop, l10n.area(plot.areaHa))),
      subtitle: Text(l10n.syncStatus(plot.syncStatus)),
      trailing: SyncStatusIcon(status: plot.syncStatus),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const new({required this.plot, required this.visit});

  final Plot plot;
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notes = visit.notes.trim();
    return ListTile(
      leading: Icon(visit.type.icon),
      title: Text(l10n.visitType(visit.type)),
      subtitle: Text(
        [
          l10n.dateTime(visit.visitedAt),
          if (notes.isNotEmpty) notes,
        ].join('\n'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: SyncStatusIcon(status: visit.syncStatus),
      onTap: () =>
          Navigator.of(context)
              .push(VisitFormPage.route(plot: plot, visit: visit)),
    );
  }
}
