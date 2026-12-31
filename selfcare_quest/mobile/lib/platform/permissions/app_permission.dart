import 'package:flutter/services.dart';

enum AppPermission { camera, photos, notifications, exactAlarms }

enum PermissionOutcome {
  granted,
  denied,
  permanentlyDenied,
  restricted,
  unavailable,
}

abstract interface class PermissionService {
  Future<PermissionOutcome> check(AppPermission permission);

  Future<PermissionOutcome> request(AppPermission permission);

  Future<bool> openAppSettings();
}

/// Platform method-channel adapter for just-in-time runtime permissions.
///
/// Permissions are never requested on app launch — callers request each
/// permission only when the user invokes the feature that needs it.
class MethodChannelPermissionService implements PermissionService {
  const MethodChannelPermissionService();

  static const channelName = 'selfcare_quest/permissions';
  static const _channel = MethodChannel(channelName);

  @override
  Future<PermissionOutcome> check(AppPermission permission) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'check',
        {'permission': permission.name},
      );
      return _parseOutcome(result);
    } on MissingPluginException {
      return PermissionOutcome.unavailable;
    } on PlatformException {
      return PermissionOutcome.unavailable;
    }
  }

  @override
  Future<PermissionOutcome> request(AppPermission permission) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'request',
        {'permission': permission.name},
      );
      return _parseOutcome(result);
    } on MissingPluginException {
      return PermissionOutcome.unavailable;
    } on PlatformException {
      return PermissionOutcome.unavailable;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  PermissionOutcome _parseOutcome(String? raw) {
    return switch (raw) {
      'granted' => PermissionOutcome.granted,
      'permanentlyDenied' => PermissionOutcome.permanentlyDenied,
      'restricted' => PermissionOutcome.restricted,
      'unavailable' => PermissionOutcome.unavailable,
      _ => PermissionOutcome.denied,
    };
  }
}
