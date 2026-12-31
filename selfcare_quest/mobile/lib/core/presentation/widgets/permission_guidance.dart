import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../platform/permissions/app_permission.dart';

/// Checks [permission] and requests it only if not already granted.
///
/// When denied, restricted, or unavailable, explains why the permission is
/// needed and offers an action to open system Settings.
Future<bool> ensurePermissionWithGuidance(
  BuildContext context, {
  required PermissionService permissionService,
  required AppPermission permission,
  required String featureReason,
}) async {
  final current = await permissionService.check(permission);
  if (current == PermissionOutcome.granted) return true;
  if (current == PermissionOutcome.unavailable) {
    if (context.mounted) {
      await _showGuidanceDialog(
        context,
        permissionService: permissionService,
        permission: permission,
        outcome: current,
        featureReason: featureReason,
      );
    }
    return false;
  }

  final outcome = current == PermissionOutcome.permanentlyDenied ||
          current == PermissionOutcome.restricted
      ? current
      : await permissionService.request(permission);

  if (outcome == PermissionOutcome.granted) return true;
  if (context.mounted) {
    await _showGuidanceDialog(
      context,
      permissionService: permissionService,
      permission: permission,
      outcome: outcome,
      featureReason: featureReason,
    );
  }
  return false;
}

Future<void> _showGuidanceDialog(
  BuildContext context, {
  required PermissionService permissionService,
  required AppPermission permission,
  required PermissionOutcome outcome,
  required String featureReason,
}) async {
  final (title, icon, settingsPath) = switch (permission) {
    AppPermission.camera => (
      'Camera access needed',
      Icons.camera_alt_outlined,
      'Settings → Apps → SelfCareQuest → Permissions → Camera',
    ),
    AppPermission.photos => (
      'Photo library access needed',
      Icons.photo_library_outlined,
      'Settings → Apps → SelfCareQuest → Permissions → Photos',
    ),
    AppPermission.notifications => (
      'Notification access needed',
      Icons.notifications_none_rounded,
      'Settings → Apps → SelfCareQuest → Notifications',
    ),
    AppPermission.exactAlarms => (
      'Exact alarm access needed',
      Icons.alarm_rounded,
      'Settings → Apps → SelfCareQuest → Alarms & reminders',
    ),
  };

  final statusNote = switch (outcome) {
    PermissionOutcome.permanentlyDenied =>
      'Access was denied previously. Enable it in system settings whenever you are ready.',
    PermissionOutcome.restricted =>
      'This permission is currently restricted on this device (for example by parental or enterprise controls).',
    PermissionOutcome.unavailable =>
      'Native permission handling is not registered on this build yet. Once the Android/iOS platform handler is installed, you can enable it in settings.',
    _ =>
      'You can keep using the rest of SelfCareQuest without it, or enable it in settings anytime.',
  };

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Row(
        children: [
          Icon(icon, color: AppTheme.lavender),
          const SizedBox(width: 10),
          Expanded(child: Text(title)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(featureReason),
          const SizedBox(height: 12),
          Text(
            statusNote,
            style: Theme.of(dialogContext).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.lavenderSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              settingsPath,
              style: const TextStyle(
                color: AppTheme.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Not now'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final opened = await permissionService.openAppSettings();
            if (!dialogContext.mounted) return;
            Navigator.pop(dialogContext);
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Open manually: $settingsPath')),
              );
            }
          },
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Open Settings'),
        ),
      ],
    ),
  );
}
