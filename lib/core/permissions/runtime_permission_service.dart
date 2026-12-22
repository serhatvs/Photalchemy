import 'package:flutter/services.dart';

/// Abstraction over OS-level runtime permission prompts for camera, coarse
/// location, and post-notification delivery.
abstract class RuntimePermissionService {
  Future<bool> requestCameraPermission();

  Future<bool> requestCoarseLocationPermission();

  Future<bool> requestNotificationPermission();

  Future<void> openAppSettings();
}

/// Default test/headless implementation where permissions are simulated in-app.
class AlwaysGrantPermissionService implements RuntimePermissionService {
  const AlwaysGrantPermissionService();

  @override
  Future<bool> requestCameraPermission() async => true;

  @override
  Future<bool> requestCoarseLocationPermission() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> openAppSettings() async {}
}

/// Android [MethodChannel]-backed permission requester communicating with
/// `MainActivity.kt` (`photalchemy/permissions`). Falls back gracefully to
/// allowing local flows when running on platforms without the channel.
class MethodChannelPermissionService implements RuntimePermissionService {
  const MethodChannelPermissionService({
    MethodChannel channel = const MethodChannel('photalchemy/permissions'),
  }) : _channel = channel;

  final MethodChannel _channel;

  Future<bool> _invokeBoolean(String method) async {
    try {
      final result = await _channel.invokeMethod<bool>(method);
      return result ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> requestCameraPermission() => _invokeBoolean('requestCamera');

  @override
  Future<bool> requestCoarseLocationPermission() =>
      _invokeBoolean('requestCoarseLocation');

  @override
  Future<bool> requestNotificationPermission() =>
      _invokeBoolean('requestNotifications');

  @override
  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } on MissingPluginException {
      // No-op on platforms without native Android settings bridge.
    } on PlatformException {
      // Ignore settings launch failure.
    }
  }
}
