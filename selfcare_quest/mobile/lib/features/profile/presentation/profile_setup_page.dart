import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/permission_guidance.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../../platform/permissions/app_permission.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    this.permissionService = const MethodChannelPermissionService(),
    super.key,
  });

  final PermissionService permissionService;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  static const _commonTimezones = [
    'UTC',
    'Asia/Kolkata',
    'Asia/Singapore',
    'Asia/Tokyo',
    'Europe/London',
    'Europe/Berlin',
    'America/New_York',
    'America/Chicago',
    'America/Los_Angeles',
    'Australia/Sydney',
  ];

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late String _timezone;
  late String _wakeTime;
  late String _sleepTime;
  late bool _notificationsEnabled;
  late bool _exactAlarmsEnabled;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final snapshot = context.read<SelfcareController>().snapshot;
    _nameController = TextEditingController(text: snapshot.displayName);
    _emailController = TextEditingController(text: snapshot.email);
    _timezone = snapshot.timezone;
    _wakeTime = snapshot.wakeTime;
    _sleepTime = snapshot.sleepTime;
    _notificationsEnabled = snapshot.notificationsEnabled;
    _exactAlarmsEnabled = snapshot.exactAlarmsEnabled;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = context.watch<SelfcareController>().snapshot;
    final avatarPath = snapshot.avatarPath;
    final hasAvatar = avatarPath != null && File(avatarPath).existsSync();
    final initial = _nameController.text.trim().isEmpty
        ? 'S'
        : String.fromCharCode(_nameController.text.trim().runes.first)
            .toUpperCase();
    final timezoneItems = _commonTimezones.contains(_timezone)
        ? _commonTimezones
        : [_timezone, ..._commonTimezones];

    return Scaffold(
      appBar: AppBar(title: const Text('Profile setup')),
      body: ResponsiveContent(
        applyTopSafeArea: false,
        maxWidth: 900,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageHeading(
                eyebrow: 'Personalize your space',
                title: 'Set up your profile',
                subtitle:
                    'Permissions are only requested when you choose a photo or turn on reminders.',
              ),
              const SizedBox(height: 20),
              SelfcareCard(
                color: AppTheme.lavenderSoft,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: Colors.white,
                      backgroundImage:
                          hasAvatar ? FileImage(File(avatarPath)) : null,
                      child: hasAvatar
                          ? null
                          : Text(
                              initial,
                              style: const TextStyle(
                                color: AppTheme.lavender,
                                fontWeight: FontWeight.w800,
                                fontSize: 28,
                              ),
                            ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _chooseAvatar,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(hasAvatar ? 'Change photo' : 'Add photo'),
                          ),
                          if (avatarPath != null)
                            TextButton(
                              onPressed: _removeAvatar,
                              child: const Text('Remove'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SelfcareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Identity',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.length < 2) {
                          return 'Enter at least 2 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) return null;
                        return trimmed.contains('@')
                            ? null
                            : 'Enter a valid email address';
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SelfcareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Timezone & daily hours',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _timezone,
                      decoration: const InputDecoration(
                        labelText: 'Timezone',
                        prefixIcon: Icon(Icons.public_rounded),
                      ),
                      items: timezoneItems
                          .map(
                            (tz) => DropdownMenuItem(
                              value: tz,
                              child: Text(tz),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _timezone = value);
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeFieldTile(
                            label: 'Wake time',
                            icon: Icons.wb_sunny_outlined,
                            value: _wakeTime,
                            onTap: () => _pickTime(isWake: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _TimeFieldTile(
                            label: 'Sleep time',
                            icon: Icons.bedtime_outlined,
                            value: _sleepTime,
                            onTap: () => _pickTime(isWake: false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SelfcareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notification & alarm preferences',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _notificationsEnabled,
                      activeColor: AppTheme.lavender,
                      title: const Text('Reminder notifications'),
                      subtitle: const Text(
                        'Requests notification permission only when turned on.',
                      ),
                      onChanged: (enabled) => _toggleNotifications(enabled),
                    ),
                    const Divider(height: 16),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _exactAlarmsEnabled,
                      activeColor: AppTheme.lavender,
                      title: const Text('Exact-time alarms'),
                      subtitle: const Text(
                        'Optional precision alarms. Requires exact-alarm permission on Android 12+.',
                      ),
                      onChanged: (enabled) => _toggleExactAlarms(enabled),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isSaving ? 'Saving…' : 'Save profile'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseAvatar() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from library'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || source == null) return;

    final permission = source == ImageSource.camera
        ? AppPermission.camera
        : AppPermission.photos;
    final granted = await ensurePermissionWithGuidance(
      context,
      permissionService: widget.permissionService,
      permission: permission,
      featureReason: source == ImageSource.camera
          ? 'Camera access lets you take a new profile photo.'
          : 'Photo library access lets you pick an existing profile photo.',
    );
    if (!granted || !mounted) return;

    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        throw StateError('Please choose a profile image smaller than 2 MB.');
      }
      final rawExtension = path.extension(image.name).isNotEmpty
          ? path.extension(image.name)
          : path.extension(image.path);
      final extension = rawExtension.replaceFirst('.', '').toLowerCase();
      if (!mounted) return;
      await context.read<SelfcareController>().uploadAvatar(
        bytes: bytes,
        extension: extension,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update profile photo: $error')),
        );
      }
    }
  }

  Future<void> _removeAvatar() async {
    try {
      await context.read<SelfcareController>().removeAvatar();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove profile photo: $error')),
        );
      }
    }
  }

  Future<void> _toggleNotifications(bool enabled) async {
    if (!enabled) {
      setState(() {
        _notificationsEnabled = false;
        _exactAlarmsEnabled = false;
      });
      return;
    }
    final granted = await ensurePermissionWithGuidance(
      context,
      permissionService: widget.permissionService,
      permission: AppPermission.notifications,
      featureReason:
          'Notification access lets SelfCareQuest deliver gentle reminders for your activities.',
    );
    if (mounted) {
      setState(() => _notificationsEnabled = granted);
    }
  }

  Future<void> _toggleExactAlarms(bool enabled) async {
    if (!enabled) {
      setState(() => _exactAlarmsEnabled = false);
      return;
    }
    final notificationsOk = await ensurePermissionWithGuidance(
      context,
      permissionService: widget.permissionService,
      permission: AppPermission.notifications,
      featureReason:
          'Exact alarms also need notification access to alert you when an activity is due.',
    );
    if (!notificationsOk || !mounted) return;

    final granted = await ensurePermissionWithGuidance(
      context,
      permissionService: widget.permissionService,
      permission: AppPermission.exactAlarms,
      featureReason:
          'Exact alarm access lets reminders ring right on the minute you choose.',
    );
    if (mounted) {
      setState(() {
        _notificationsEnabled = true;
        _exactAlarmsEnabled = granted;
      });
    }
  }

  Future<void> _pickTime({required bool isWake}) async {
    final current = _parseTime(isWake ? _wakeTime : _sleepTime);
    final picked = await showTimePicker(context: context, initialTime: current);
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isWake) {
        _wakeTime = formatted;
      } else {
        _sleepTime = formatted;
      }
    });
  }

  TimeOfDay _parseTime(String hhmm) {
    final parts = hhmm.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 7,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await context.read<SelfcareController>().updateProfile(
        displayName: _nameController.text,
        email: _emailController.text,
        timezone: _timezone,
        wakeTime: _wakeTime,
        sleepTime: _sleepTime,
        notificationsEnabled: _notificationsEnabled,
        exactAlarmsEnabled: _exactAlarmsEnabled,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile preferences saved.')),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save profile: $error')),
        );
      }
    }
  }
}

class _TimeFieldTile extends StatelessWidget {
  const _TimeFieldTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.cardBorderColor(context)),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.lavender, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(value, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
