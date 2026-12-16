import 'dart:async';

import 'package:fieldlog/l10n/gen/app_localizations.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class OfflineMapPage extends StatelessWidget {
  const OfflineMapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = OfflineMapCubit(
          installer: context.read<OfflineMapInstaller>(),
        );
        unawaited(cubit.load());
        return cubit;
      },
      child: const OfflineMapView(),
    );
  }
}

class OfflineMapView extends StatelessWidget {
  const OfflineMapView({this.mapBuilder = _buildMap, super.key});

  /// Replaced in widget tests, where the native map is not available.
  final Widget Function(String style) mapBuilder;

  static Widget _buildMap(String style) => _FaroMap(style: style);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mapTitle)),
      body: BlocBuilder<OfflineMapCubit, OfflineMapState>(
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
          OfflineMapReady(:final style) => mapBuilder(style),
        },
      ),
    );
  }
}

class _FaroMap extends StatelessWidget {
  const _FaroMap({required this.style});

  final String style;

  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.json(style),
        initCamera: const CameraUpdate.position(
          center: Geographic(lon: -7.935, lat: 37.03),
          zoom: 12,
        ),
        minZoom: 9,
        maxZoom: 18,
      ),
      // The licence of the map data requires a visible attribution.
      children: const [MapScalebar(), SourceAttribution(keepExpanded: true)],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.action});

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
