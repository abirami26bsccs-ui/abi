import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart' as platform;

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

/// Plugin adapter for just-in-time runtime permissions.
///
/// Permissions are never requested on app launch — callers request each
/// permission only when the user invokes the feature that needs it.
class PlatformPermissionService implements PermissionService {
  const PlatformPermissionService();

  @override
  Future<PermissionOutcome> check(AppPermission permission) async {
    final status = await _permissionFor(permission).status;
    return _parseOutcome(status);
  }

  @override
  Future<PermissionOutcome> request(AppPermission permission) async {
    final status = await _permissionFor(permission).request();
    return _parseOutcome(status);
  }

  @override
  Future<bool> openAppSettings() {
    return platform.openAppSettings();
  }

  platform.Permission _permissionFor(AppPermission permission) {
    return switch (permission) {
      AppPermission.camera => platform.Permission.camera,
      AppPermission.photos => platform.Permission.photos,
      AppPermission.notifications => platform.Permission.notification,
      AppPermission.exactAlarms =>
        defaultTargetPlatform == TargetPlatform.android
            ? platform.Permission.scheduleExactAlarm
            : platform.Permission.notification,
    };
  }

  PermissionOutcome _parseOutcome(platform.PermissionStatus status) {
    if (status.isGranted || status.isLimited) return PermissionOutcome.granted;
    if (status.isPermanentlyDenied) return PermissionOutcome.permanentlyDenied;
    if (status.isRestricted) return PermissionOutcome.restricted;
    return PermissionOutcome.denied;
  }
}
