import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/map/sync_status_colors.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// Draws a [FieldMapConfig] with the native MapLibre map.
final class MapLibreRenderer implements MapRenderer {
  const new();

  @override
  Widget render(FieldMapConfig config) => _NativeMap(config: config);
}

class _NativeMap extends StatelessWidget {
  const new({required this.config});

  final FieldMapConfig config;

  @override
  Widget build(BuildContext context) {
    final onTap = config.onTap;
    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.json(config.style),
        initCamera: CameraUpdate.position(
          center: _geographic(config.center),
          zoom: config.zoom,
        ),
        minZoom: 9,
        maxZoom: 18,
      ),
      onClick: onTap == null
          ? null
          : (event) =>
                onTap(GeoPoint(lng: event.point.lon, lat: event.point.lat)),
      layers: [..._plotLayers(context), ..._draftLayers(), ..._markerLayer()],
      // The licence of the map data requires a visible attribution.
      children: const [MapScalebar(), SourceAttribution(keepExpanded: true)],
    );
  }

  /// One layer per sync status, because a layer has a single color.
  Iterable<Layer> _plotLayers(BuildContext context) sync* {
    final onPlotTap = config.onPlotTap;
    for (final status in SyncStatus.values) {
      final plots = [
        for (final plot in config.plots)
          if (plot.status == status && plot.boundary.length >= 3) plot,
      ];
      if (plots.isEmpty) continue;
      final color = status.color(Theme.of(context).colorScheme);
      yield PolygonLayer(
        polygons: [
          for (final plot in plots)
            Feature(geometry: Polygon.from([_closed(plot.boundary)])),
        ],
        color: .literal(color.withValues(alpha: 0.45)),
        outlineColor: .literal(color),
        onClick: onPlotTap == null
            ? null
            : (event) => onPlotTap(plots[event.index].id),
      );
      // The outline of a fill is one pixel wide; a line makes it visible
      // when the map is zoomed out.
      yield PolylineLayer(
        polylines: [
          for (final plot in plots)
            Feature(geometry: LineString.from(_closed(plot.boundary))),
        ],
        color: .literal(color),
        width: const .literal(2.5),
      );
    }
  }

  Iterable<Layer> _draftLayers() sync* {
    final draft = config.draft;
    if (draft.isEmpty) return;
    const color = Color(0xFF1565C0);
    if (draft.length >= 3) {
      yield PolygonLayer(
        polygons: [
          Feature(geometry: Polygon.from([_closed(draft)])),
        ],
        color: .literal(color.withValues(alpha: 0.2)),
        outlineColor: const .literal(color),
      );
    }
    if (draft.length >= 2) {
      yield PolylineLayer(
        polylines: [
          Feature(
            geometry: LineString.from([for (final p in draft) _geographic(p)]),
          ),
        ],
        color: const .literal(color),
        width: const .literal(3),
      );
    }
    yield CircleLayer(
      points: [
        for (final point in draft) Feature(geometry: Point(_geographic(point))),
      ],
      radius: const .literal(6),
      color: const .literal(Colors.white),
      strokeColor: const .literal(color),
      strokeWidth: const .literal(2),
    );
  }

  Iterable<Layer> _markerLayer() sync* {
    final marker = config.marker;
    if (marker == null) return;
    yield CircleLayer(
      points: [Feature(geometry: Point(_geographic(marker)))],
      radius: const .literal(9),
      color: const .literal(Color(0xFFD84315)),
      strokeColor: const .literal(Colors.white),
      strokeWidth: const .literal(3),
    );
  }

  static List<Geographic> _closed(List<GeoPoint> ring) => [
    for (final point in ring) _geographic(point),
    _geographic(ring.first),
  ];

  static Geographic _geographic(GeoPoint point) =>
      Geographic(lon: point.lng, lat: point.lat);
}
