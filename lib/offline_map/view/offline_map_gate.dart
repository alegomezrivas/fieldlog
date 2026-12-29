import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [builder] once the offline map files are on the device, and a
/// message while they are prepared or if they could not be.
///
/// Reads the [OfflineMapCubit] that the app provides for every screen.
class OfflineMapGate extends StatelessWidget {
  const new({required this.builder, super.key});

  final Widget Function(String style) builder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<OfflineMapCubit, OfflineMapState>(
      builder: (context, state) => switch (state) {
        OfflineMapLoading() => _Message(
          text: l10n.mapLoading,
          action: const CircularProgressIndicator(),
        ),
        OfflineMapFailure() => _Message(
          text: l10n.mapError,
          action: FilledButton(
            onPressed: () => context.read<OfflineMapCubit>().load(),
            child: Text(l10n.retry),
          ),
        ),
        OfflineMapReady(:final style) => builder(style),
      },
    );
  }
}

class _Message extends StatelessWidget {
  const new({required this.text, required this.action});

  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(text, textAlign: TextAlign.center),
            action,
          ],
        ),
      ),
    );
  }
}
