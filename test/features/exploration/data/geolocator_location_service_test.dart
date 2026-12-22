import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/exploration/data/geolocator_location_service.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

class _FakeDeviceLocationProvider implements DeviceLocationProvider {
  bool serviceEnabled = true;
  DeviceLocationPermission permission = DeviceLocationPermission.denied;
  DeviceLocationPermission permissionAfterRequest =
      DeviceLocationPermission.granted;
  DeviceCoordinates coordinates = const DeviceCoordinates(
    latitude: 38.72051,
    longitude: 35.48264,
  );
  int permissionRequests = 0;
  int positionRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<DeviceLocationPermission> checkPermission() async => permission;

  @override
  Future<DeviceLocationPermission> requestPermission() async {
    permissionRequests += 1;
    permission = permissionAfterRequest;
    return permission;
  }

  @override
  Future<DeviceCoordinates> getCurrentCoordinates() async {
    positionRequests += 1;
    return coordinates;
  }
}

void main() {
  group('GeolocatorLocationService', () {
    test('does not access platform location before explicit opt-in', () async {
      final provider = _FakeDeviceLocationProvider();
      final service = GeolocatorLocationService(provider: provider);

      expect(service.permission, LocationPermission.denied);
      expect(service.currentLocation, isNull);
      final snapshot = await service.getCurrentSnapshot();
      expect(snapshot.permission, LocationPermission.denied);
      expect(snapshot.location, isNull);
      expect(provider.positionRequests, 0);
    });

    test('requests opt-in and exposes only quantized device coordinates',
        () async {
      final provider = _FakeDeviceLocationProvider();
      final service = GeolocatorLocationService(provider: provider);

      expect(await service.requestPermission(), LocationPermission.granted);
      await service.setOptOut(false);

      expect(provider.permissionRequests, 1);
      expect(provider.positionRequests, 1);
      expect(service.currentLocation?.latitude, 38.72);
      expect(service.currentLocation?.longitude, 35.48);
      expect(service.currentCellName, '38.72:35.48');
      expect(service.availableCells, hasLength(1));
      expect(service.availableCells.single.name, 'Current area');

      final snapshot = await service.getCurrentSnapshot();
      expect(snapshot.isLocationActive, isTrue);
      expect(snapshot.location?.cellKey, '38.72:35.48');
      expect(provider.positionRequests, 2);

      await service.setOptOut(true);
      expect(service.permission, LocationPermission.optedOut);
      expect(service.currentLocation, isNull);
      expect(service.availableCells, isEmpty);
    });

    test('keeps location unavailable when permission is denied', () async {
      final provider = _FakeDeviceLocationProvider()
        ..permissionAfterRequest = DeviceLocationPermission.deniedForever;
      final service = GeolocatorLocationService(provider: provider);

      expect(await service.requestPermission(), LocationPermission.denied);
      await service.setOptOut(false);

      expect(service.currentLocation, isNull);
      expect(provider.positionRequests, 0);
    });

    test('does not expose coordinates when device location is disabled',
        () async {
      final provider = _FakeDeviceLocationProvider()..serviceEnabled = false;
      final service = GeolocatorLocationService(provider: provider);

      expect(await service.requestPermission(), LocationPermission.denied);
      expect(service.currentLocation, isNull);
      expect(provider.permissionRequests, 0);
      expect(provider.positionRequests, 0);
    });

    test('rejects invalid coordinates from the platform provider', () async {
      final provider = _FakeDeviceLocationProvider()
        ..permission = DeviceLocationPermission.granted
        ..coordinates = const DeviceCoordinates(
          latitude: 91,
          longitude: 35,
        );
      final service = GeolocatorLocationService(provider: provider);

      expect(await service.requestPermission(), LocationPermission.granted);
      await service.setOptOut(false);

      expect(service.permission, LocationPermission.denied);
      expect(service.currentLocation, isNull);
    });
  });
}
