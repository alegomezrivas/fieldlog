import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/offline_map/view/offline_map_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A plot as the map draws it.
final class MapPlot extends Equatable {
  const new({required this.id, required this.boundary, required this.status});

  factory of(Plot plot) =>
      MapPlot(id: plot.id, boundary: plot.boundary, status: plot.syncStatus);

  final String id;
  final List<GeoPoint> boundary;
  final SyncStatus status;

  @override
  List<Object?> get props => [id, boundary, status];
}

/// Everything a screen wants to show on the map and hear back from it.
///
/// The native map draws it. Widget tests read it instead, because the native
/// map does not run there.
@immutable
final class FieldMapConfig {
  const new({
    required this.style,
    required this.center,
    this.zoom = 12,
    this.plots = const [],
    this.draft = const [],
    this.marker,
    this.onTap,
    this.onPlotTap,
  });

  /// Map style JSON whose sources are files on the device.
  final String style;
  final GeoPoint center;
  final double zoom;
  final List<MapPlot> plots;

  /// Outline being drawn, one point per tap.
  final List<GeoPoint> draft;

  /// A single position, such as the place of a visit.
  final GeoPoint? marker;

  final ValueChanged<GeoPoint>? onTap;
  final ValueChanged<String>? onPlotTap;
}

/// Turns a [FieldMapConfig] into a map widget.
abstract interface class MapRenderer {
  Widget render(FieldMapConfig config);
}

/// Where the map opens: the farmland north of Faro, with the demo plots.
const faroCenter = GeoPoint(lng: -7.925, lat: 37.064);

/// A map of the offline area, once its files are ready.
class FieldMap extends StatelessWidget {
  const new({
    this.center = faroCenter,
    this.zoom = 12,
    this.plots = const [],
    this.draft = const [],
    this.marker,
    this.onTap,
    this.onPlotTap,
    super.key,
  });

  final GeoPoint center;
  final double zoom;
  final List<MapPlot> plots;
  final List<GeoPoint> draft;
  final GeoPoint? marker;
  final ValueChanged<GeoPoint>? onTap;
  final ValueChanged<String>? onPlotTap;

  @override
  Widget build(BuildContext context) {
    final renderer = context.read<MapRenderer>();
    return OfflineMapGate(
      builder: (style) => renderer.render(
        FieldMapConfig(
          style: style,
          center: center,
          zoom: zoom,
          plots: plots,
          draft: draft,
          marker: marker,
          onTap: onTap,
          onPlotTap: onPlotTap,
        ),
      ),
    );
  }
}
