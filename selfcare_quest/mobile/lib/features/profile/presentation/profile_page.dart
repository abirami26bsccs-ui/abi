import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../proofs/presentation/proof_upload_page.dart';
import '../../sound_settings/presentation/sound_settings_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final profile = controller.snapshot;
    final initial = profile.displayName.trim().isEmpty
        ? 'S'
        : String.fromCharCode(profile.displayName.runes.first).toUpperCase();

    return Scaffold(
      body: ResponsiveContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Your space',
              title: 'Profile',
              subtitle: 'A little corner for your wellbeing journey.',
            ),
            const SizedBox(height: 20),
            SelfcareCard(
              color: AppTheme.lavenderSoft,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppTheme.lavender,
                        fontWeight: FontWeight.w800,
                        fontSize: 25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.displayName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.email.isEmpty
                              ? 'Add an email if you like'
                              : profile.email,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit profile',
                    onPressed: () => _editProfile(context),
                    icon: const Icon(Icons.edit_outlined),
                    color: AppTheme.lavender,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _ProfileMetric(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Completed',
                    value: '${controller.completedCount}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ProfileMetric(
                    icon: Icons.stars_rounded,
                    label: 'Quest points',
                    value: '${controller.points}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            const SectionTitle(title: 'Your preferences'),
            const SizedBox(height: 12),
            _ProfileLink(
              icon: Icons.graphic_eq_rounded,
              title: 'Sound settings',
              subtitle: profile.soundsEnabled ? 'Sound on' : 'Sound off',
              onTap: () => _open(context, const SoundSettingsPage()),
            ),
            const SizedBox(height: 10),
            _ProfileLink(
              icon: Icons.photo_library_outlined,
              title: 'Proof of care',
              subtitle:
                  '${controller.proofs.length} ${controller.proofs.length == 1 ? 'moment' : 'moments'} saved on this device',
              onTap: () => _open(context, const ProofUploadPage()),
            ),
            const SizedBox(height: 20),
            SelfcareCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: AppTheme.lavender,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Your profile, reminders, and photos are stored locally '
                      'on this device. You stay in control of your journey.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => page),
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final controller = context.read<SelfcareController>();
    final nameController = TextEditingController(
      text: controller.snapshot.displayName,
    );
    final emailController = TextEditingController(
      text: controller.snapshot.email,
    );
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit your profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Add your name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  return value.contains('@') ? null : 'Enter a valid email';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      try {
        await controller.updateProfile(
          displayName: nameController.text,
          email: emailController.text,
        );
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not update profile: $error')),
          );
        }
      }
    }
    nameController.dispose();
    emailController.dispose();
  }
}

class _ProfileMetric extends StatelessWidget {
  const _ProfileMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SelfcareCard(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.lavender),
          const SizedBox(height: 10),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SelfcareCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        leading: SoftIcon(icon: icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
