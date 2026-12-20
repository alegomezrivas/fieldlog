import 'package:field_database/field_database.dart' show GeoPoint;
import 'package:field_repository/src/models/plot.dart';

/// Reads and writes plots. The only entry point for plot changes.
abstract interface class PlotRepository {
  /// Stores a new plot and queues its creation for the server.
  ///
  /// Throws an [ArgumentError] if the data is not valid. Nothing is stored
  /// unless both the plot and its operation are written.
  Future<Plot> createPlot({
    required String name,
    required String crop,
    required List<GeoPoint> boundary,
    required double areaHa,
  });
}
