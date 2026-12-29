import 'package:equatable/equatable.dart';
import 'package:field_repository/field_repository.dart' show GeoPoint;
import 'package:geolocator/geolocator.dart';

/// Result of asking for the current position.
sealed class LocationResult extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

final class LocationFound extends LocationResult {
  const new(this.point, this.accuracyM);

  final GeoPoint point;

  /// Radius of the area where the device probably is, in metres.
  final double accuracyM;

  @override
  List<Object?> get props => [point, accuracyM];
}

/// The user did not allow the app to read the position.
final class LocationDenied extends LocationResult {
  const new();
}

/// Location is turned off on the device.
final class LocationServiceOff extends LocationResult {
  const new();
}

/// No position arrived in time.
final class LocationUnavailable extends LocationResult {
  const new();
}

abstract interface class LocationService {
  /// Asks for permission if needed, then reads the current position.
  Future<LocationResult> current();
}

final class GeolocatorLocationService implements LocationService {
  const new();

  @override
  Future<LocationResult> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceOff();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return const LocationDenied();
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationFound(
        GeoPoint(lng: position.longitude, lat: position.latitude),
        position.accuracy,
      );
    } on Exception {
      return const LocationUnavailable();
    }
  }
}
