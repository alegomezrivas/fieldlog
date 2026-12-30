import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/plot_form/cubit/plot_form_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Creates a plot, or edits [plot] when one is given.
class PlotFormPage extends StatelessWidget {
  const new({this.plot, super.key});

  final Plot? plot;

  static Route<void> route([Plot? plot]) =>
      MaterialPageRoute(builder: (_) => PlotFormPage(plot: plot));

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PlotFormCubit(
        repository: context.read<PlotRepository>(),
        initial: plot,
      ),
      child: PlotFormView(plot: plot),
    );
  }
}

class PlotFormView extends StatelessWidget {
  const new({this.plot, super.key});

  final Plot? plot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plot = this.plot;
    return BlocListener<PlotFormCubit, PlotFormState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == PlotFormStatus.saved) {
          Navigator.of(context).pop();
        } else if (state.status == PlotFormStatus.failure) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(l10n.saveError)));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(plot == null ? l10n.newPlot : l10n.editPlot),
          actions: const [_SaveButton()],
        ),
        body: Column(
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Positioned.fill(
                    child:
                        BlocSelector<
                          PlotFormCubit,
                          PlotFormState,
                          List<GeoPoint>
                        >(
                          selector: (state) => state.boundary,
                          builder: (context, boundary) => FieldMap(
                            center: plot == null
                                ? faroCenter
                                : centerOf(plot.boundary),
                            zoom: plot == null ? 14.5 : 16,
                            draft: boundary,
                            onTap: context.read<PlotFormCubit>().pointAdded,
                          ),
                        ),
                  ),
                  const Positioned(top: 8, right: 8, child: _OutlineTools()),
                ],
              ),
            ),
            const Expanded(flex: 2, child: _Fields()),
          ],
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final saving = context.select<PlotFormCubit, bool>(
      (cubit) => cubit.state.status == PlotFormStatus.saving,
    );
    return TextButton(
      onPressed: saving ? null : context.read<PlotFormCubit>().save,
      child: Text(context.l10n.save),
    );
  }
}

class _OutlineTools extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PlotFormCubit>();
    final hasPoints = context.select<PlotFormCubit, bool>(
      (cubit) => cubit.state.boundary.isNotEmpty,
    );
    return Card(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.undoPoint,
            icon: const Icon(Icons.undo),
            onPressed: hasPoints ? cubit.lastPointRemoved : null,
          ),
          IconButton(
            tooltip: l10n.clearPoints,
            icon: const Icon(Icons.layers_clear_outlined),
            onPressed: hasPoints ? cubit.pointsCleared : null,
          ),
        ],
      ),
    );
  }
}

class _Fields extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PlotFormCubit>();
    final state = context.watch<PlotFormCubit>().state;
    final scheme = Theme.of(context).colorScheme;
    final boundaryError = state.showErrors && state.boundaryIncomplete;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          boundaryError ? l10n.plotBoundaryRequired : l10n.plotBoundaryHint,
          style: TextStyle(color: boundaryError ? scheme.error : null),
        ),
        const SizedBox(height: 4),
        Text(
          '${l10n.plotAreaLabel}: ${l10n.areaValue(l10n.area(state.areaHa))}',
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: state.name,
          decoration: InputDecoration(
            labelText: l10n.plotNameLabel,
            errorText: state.showErrors && state.nameMissing
                ? l10n.plotNameRequired
                : null,
          ),
          textCapitalization: TextCapitalization.sentences,
          onChanged: cubit.nameChanged,
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: state.crop,
          decoration: InputDecoration(labelText: l10n.plotCropLabel),
          textCapitalization: TextCapitalization.sentences,
          onChanged: cubit.cropChanged,
        ),
      ],
    );
  }
}
