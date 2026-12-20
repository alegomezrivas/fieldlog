import 'package:field_database/field_database.dart' show GeoPoint;
import 'package:field_repository/src/models/plot.dart';

/// Reads and writes plots. The only entry point for plot changes.
abstract interface class PlotRepository {
  /// Plots that are not deleted, sorted by name, with their sync status.
  ///
  /// Emits again whenever a plot or its pending operations change.
  Stream<List<Plot>> watchPlots();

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

  /// Saves the name, crop, boundary and area of [plot] and queues the change.
  ///
  /// Throws an [ArgumentError] if the data is not valid and a [StateError] if
  /// the plot does not exist or was deleted.
  Future<void> updatePlot(Plot plot);

  /// Deletes the plot and its visits and queues the deletion if needed.
  ///
  /// Throws a [StateError] while the plot has an unresolved conflict. Deleting
  /// a plot that does not exist or is already deleted does nothing.
  Future<void> deletePlot(String id);
}
