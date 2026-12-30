import 'dart:async';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/geo/geo_math.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/l10n/labels.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/visit_form/cubit/visit_form_cubit.dart';
import 'package:fieldlog/visit_photos/cubit/visit_photos_cubit.dart';
import 'package:fieldlog/visit_photos/view/visit_photos_section.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Records a visit to [plot], or edits [visit] when one is given.
class VisitFormPage extends StatelessWidget {
  const new({required this.plot, this.visit, super.key});

  final Plot plot;
  final Visit? visit;

  static Route<void> route({required Plot plot, Visit? visit}) =>
      MaterialPageRoute(
        builder: (_) => VisitFormPage(plot: plot, visit: visit),
      );

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            final cubit = VisitFormCubit(
              repository: context.read<VisitRepository>(),
              location: context.read<LocationService>(),
              plot: plot,
              initial: visit,
            );
            // A new visit starts where the user is.
            if (visit == null) unawaited(cubit.locate());
            return cubit;
          },
        ),
        BlocProvider(
          create: (context) => VisitPhotosCubit(
            repository: context.read<PhotoRepository>(),
            files: context.read<PhotoFiles>(),
            source: context.read<PhotoSource>(),
            visitId: visit?.id,
          ),
        ),
      ],
      child: const VisitFormView(),
    );
  }
}

class VisitFormView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<VisitFormCubit>();
    return BlocListener<VisitFormCubit, VisitFormState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) async {
        final message = switch (state.status) {
          VisitFormStatus.failure => l10n.saveError,
          VisitFormStatus.deleteBlocked => l10n.deleteVisitConflict,
          _ => null,
        };
        final savedVisitId = state.savedVisitId;
        if (state.status == VisitFormStatus.saved && savedVisitId != null) {
          final navigator = Navigator.of(context);
          // Photos taken before the first save now get their visit.
          await context.read<VisitPhotosCubit>().attachTo(savedVisitId);
          navigator.pop();
        } else if (state.status == VisitFormStatus.deleted) {
          Navigator.of(context).pop();
        } else if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(cubit.isEditing ? l10n.editVisit : l10n.newVisit),
          actions: [
            if (cubit.isEditing)
              IconButton(
                tooltip: l10n.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirmDelete(context),
              ),
            const _SaveButton(),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              flex: 3,
              child: BlocSelector<VisitFormCubit, VisitFormState, GeoPoint?>(
                selector: (state) => state.position,
                builder: (context, position) => FieldMap(
                  center: centerOf(cubit.plot.boundary),
                  zoom: 15.5,
                  plots: [MapPlot.of(cubit.plot)],
                  marker: position,
                  onTap: cubit.pointPicked,
                ),
              ),
            ),
            const Expanded(flex: 4, child: _Fields()),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<VisitFormCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteVisitTitle),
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
    if (confirmed ?? false) await cubit.delete();
  }
}

class _SaveButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final saving = context.select<VisitFormCubit, bool>(
      (cubit) => cubit.state.status == VisitFormStatus.saving,
    );
    return TextButton(
      onPressed: saving ? null : context.read<VisitFormCubit>().save,
      child: Text(context.l10n.save),
    );
  }
}

class _Fields extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<VisitFormCubit>();
    final state = context.watch<VisitFormCubit>().state;
    final locating = state.location == LocationStatus.locating;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _PositionInfo(state: state, outsidePlot: cubit.isOutsidePlot),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: locating ? null : cubit.locate,
            icon: locating
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(locating ? l10n.locating : l10n.useMyLocation),
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<VisitType>(
          initialValue: state.type,
          decoration: InputDecoration(labelText: l10n.visitTypeLabel),
          items: [
            for (final type in VisitType.values)
              DropdownMenuItem(
                value: type,
                child: Row(
                  spacing: 12,
                  children: [Icon(type.icon), Text(l10n.visitType(type))],
                ),
              ),
          ],
          onChanged: (type) {
            if (type != null) cubit.typeChanged(type);
          },
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(l10n.visitDateLabel),
          subtitle: Text(l10n.dateTime(state.visitedAt)),
          onTap: () => _pickDate(context, state.visitedAt),
        ),
        TextFormField(
          initialValue: state.notes,
          decoration: InputDecoration(labelText: l10n.visitNotesLabel),
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          onChanged: cubit.notesChanged,
        ),
        const SizedBox(height: 16),
        const VisitPhotosSection(),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context, DateTime current) async {
    final cubit = context.read<VisitFormCubit>();
    final local = current.toLocal();
    final date = await showDatePicker(
      context: context,
      initialDate: local,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(local),
    );
    if (time == null) return;
    cubit.dateChanged(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }
}

class _PositionInfo extends StatelessWidget {
  const new({required this.state, required this.outsidePlot});

  final VisitFormState state;
  final bool outsidePlot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final accuracy = state.accuracyM;

    final source = state.position == null
        ? null
        : accuracy == null
        ? l10n.locationManual
        : l10n.locationAccuracy(accuracy.round());
    final problem = switch (state.location) {
      LocationStatus.denied => l10n.locationDenied,
      LocationStatus.off => l10n.locationOff,
      LocationStatus.unavailable => l10n.locationUnavailable,
      _ when outsidePlot => l10n.outsidePlot,
      _ when state.position == null => l10n.locationMissing,
      _ => null,
    };
    final isError = state.showErrors && state.positionMissing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        if (source != null) Text(source),
        if (problem != null)
          Text(
            problem,
            style: TextStyle(
              color: isError || outsidePlot ? scheme.error : null,
            ),
          ),
      ],
    );
  }
}
