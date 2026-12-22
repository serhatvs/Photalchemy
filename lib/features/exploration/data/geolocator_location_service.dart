import 'package:geolocator/geolocator.dart' as geo;
import 'package:photalchemy/features/exploration/domain/location_service.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

enum DeviceLocationPermission { denied, deniedForever, granted }

/// Coordinates returned by the platform boundary. They are quantized by
/// [GeolocatorLocationService] before they reach the app's location contract.
class DeviceCoordinates {
  const DeviceCoordinates({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

/// Injectable platform boundary used by [GeolocatorLocationService].
abstract interface class DeviceLocationProvider {
  Future<bool> isLocationServiceEnabled();

  Future<DeviceLocationPermission> checkPermission();

  Future<DeviceLocationPermission> requestPermission();

  Future<DeviceCoordinates> getCurrentCoordinates();
}

class GeolocatorDeviceLocationProvider implements DeviceLocationProvider {
  const GeolocatorDeviceLocationProvider();

  @override
  Future<bool> isLocationServiceEnabled() =>
      geo.Geolocator.isLocationServiceEnabled();

  @override
  Future<DeviceLocationPermission> checkPermission() async =>
      _mapPermission(await geo.Geolocator.checkPermission());

  @override
  Future<DeviceLocationPermission> requestPermission() async =>
      _mapPermission(await geo.Geolocator.requestPermission());

  @override
  Future<DeviceCoordinates> getCurrentCoordinates() async {
    final position = await geo.Geolocator.getCurrentPosition(
      locationSettings: const geo.LocationSettings(
        accuracy: geo.LocationAccuracy.low,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return DeviceCoordinates(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  DeviceLocationPermission _mapPermission(geo.LocationPermission permission) =>
      switch (permission) {
        geo.LocationPermission.deniedForever =>
          DeviceLocationPermission.deniedForever,
        geo.LocationPermission.denied ||
        geo.LocationPermission.unableToDetermine =>
          DeviceLocationPermission.denied,
        geo.LocationPermission.always ||
        geo.LocationPermission.whileInUse =>
          DeviceLocationPermission.granted,
      };
}

/// Foreground-only location service exposing only coarse in-memory cells.
///
/// Precise coordinates are read from the platform only after opt-in, converted
/// immediately to a ~1.1km cell, and never retained or persisted.
class GeolocatorLocationService implements LocationService {
  GeolocatorLocationService({
    DeviceLocationProvider provider = const GeolocatorDeviceLocationProvider(),
  }) : _provider = provider;

  final DeviceLocationProvider _provider;
  LocationPermission _permission = LocationPermission.denied;
  CoarseLocation? _currentLocation;

  @override
  LocationPermission get permission => _permission;

  @override
  CoarseLocation? get currentLocation =>
      _permission == LocationPermission.granted ? _currentLocation : null;

  @override
  String get currentCellName =>
      currentLocation?.cellKey ?? 'Location unavailable';

  @override
  List<ExplorationCellPreset> get availableCells {
    final location = currentLocation;
    if (location == null) return const [];
    return [
      ExplorationCellPreset(name: 'Current area', location: location),
    ];
  }

  @override
  Future<LocationSnapshot> getCurrentSnapshot() async {
    if (_permission != LocationPermission.granted) {
      return LocationSnapshot(permission: _permission);
    }

    final platformPermission = await _provider.checkPermission();
    if (platformPermission != DeviceLocationPermission.granted) {
      _clearLocation(LocationPermission.denied);
      return LocationSnapshot(permission: _permission);
    }

    final location = await _readCoarseLocation();
    if (location == null) {
      return LocationSnapshot(permission: _permission);
    }

    return LocationSnapshot(
      permission: _permission,
      location: location,
      cellName: location.cellKey,
    );
  }

  @override
  Future<LocationPermission> requestPermission() async {
    if (!await _provider.isLocationServiceEnabled()) {
      _clearLocation(LocationPermission.denied);
      return _permission;
    }

    var status = await _provider.checkPermission();
    if (status == DeviceLocationPermission.denied) {
      status = await _provider.requestPermission();
    }

    if (status == DeviceLocationPermission.granted) {
      _permission = LocationPermission.granted;
      return _permission;
    }

    _clearLocation(LocationPermission.denied);
    return _permission;
  }

  @override
  Future<void> setOptOut(bool optedOut) async {
    if (optedOut) {
      _clearLocation(LocationPermission.optedOut);
      return;
    }

    if (_permission != LocationPermission.granted) {
      return;
    }

    final location = await _readCoarseLocation();
    if (location == null) {
      _clearLocation(LocationPermission.denied);
    }
  }

  @override
  void selectCell(ExplorationCellPreset preset) {
    // Production location comes from the device and cannot be preset by the UI.
  }

  Future<CoarseLocation?> _readCoarseLocation() async {
    if (!await _provider.isLocationServiceEnabled()) {
      _currentLocation = null;
      return null;
    }

    try {
      final coordinates = await _provider.getCurrentCoordinates();
      final latitude = coordinates.latitude;
      final longitude = coordinates.longitude;
      if (!latitude.isFinite ||
          !longitude.isFinite ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        _currentLocation = null;
        return null;
      }

      final coarse = CoarseLocation.fromCoordinates(latitude, longitude);
      _currentLocation = coarse;
      return coarse;
    } on Exception {
      _currentLocation = null;
      return null;
    }
  }

  void _clearLocation(LocationPermission permission) {
    _permission = permission;
    _currentLocation = null;
  }
}
