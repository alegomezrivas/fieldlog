import 'package:field_repository/field_repository.dart' show GeoPoint;
import 'package:fieldlog/geo/geo_math.dart';

/// Made-up plots around Faro that the demo server holds on its first launch,
/// so the app has something to sync and show.
List<Map<String, Object?>> demoPlotPayloads(DateTime now) => [
  _plot('demo-plot-1', 'Quinta do Rio Seco', 'Citrus', now, const [
    GeoPoint(lng: -7.9370, lat: 37.0440),
    GeoPoint(lng: -7.9335, lat: 37.0442),
    GeoPoint(lng: -7.9332, lat: 37.0462),
    GeoPoint(lng: -7.9368, lat: 37.0459),
  ]),
  _plot('demo-plot-2', 'Olival de Estoi', 'Olive', now, const [
    GeoPoint(lng: -7.8975, lat: 37.0835),
    GeoPoint(lng: -7.8930, lat: 37.0832),
    GeoPoint(lng: -7.8928, lat: 37.0860),
    GeoPoint(lng: -7.8972, lat: 37.0864),
  ]),
  _plot('demo-plot-3', 'Amendoal da Conceição', 'Almond', now, const [
    GeoPoint(lng: -7.9070, lat: 37.0590),
    GeoPoint(lng: -7.9030, lat: 37.0588),
    GeoPoint(lng: -7.9025, lat: 37.0612),
    GeoPoint(lng: -7.9068, lat: 37.0615),
  ]),
  _plot('demo-plot-4', 'Alfarrobal de Bordeira', 'Carob', now, const [
    GeoPoint(lng: -7.9575, lat: 37.0690),
    GeoPoint(lng: -7.9530, lat: 37.0688),
    GeoPoint(lng: -7.9532, lat: 37.0718),
    GeoPoint(lng: -7.9573, lat: 37.0716),
  ]),
];

Map<String, Object?> _plot(
  String id,
  String name,
  String crop,
  DateTime now,
  List<GeoPoint> boundary,
) => {
  'id': id,
  'name': name,
  'crop': crop,
  'boundary': [
    for (final point in boundary) [point.lng, point.lat],
  ],
  'areaHa': double.parse(areaHa(boundary).toStringAsFixed(2)),
  'updatedAt': now.toUtc().toIso8601String(),
};
