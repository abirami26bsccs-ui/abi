import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../missed_alerts/presentation/missed_alerts_page.dart';
import '../../proofs/presentation/proof_upload_page.dart';
import '../../rewards/domain/entities/reward.dart';
import '../../rewards/presentation/rewards_page.dart';
import '../../sound_settings/presentation/sound_settings_page.dart';
import 'profile_setup_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({this.onSignOut, super.key});

  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final profile = controller.snapshot;
    final missedCount = controller.missedAt(DateTime.now()).length;
    final claimedCount = profile.claimedRewardIds.length;
    final initial = profile.displayName.trim().isEmpty
        ? 'S'
        : String.fromCharCode(profile.displayName.runes.first).toUpperCase();

    return Scaffold(
      body: ResponsiveContent(
        maxWidth: 900,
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
                  Builder(
                    builder: (context) {
                      final avatarPath = profile.avatarPath;
                      final hasAvatar =
                          avatarPath != null && File(avatarPath).existsSync();
                      return CircleAvatar(
                        radius: 34,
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
                                  fontSize: 25,
                                ),
                              ),
                      );
                    },
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.displayName,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.email.isEmpty
                              ? 'Add an email if you like'
                              : profile.email,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${profile.timezone} · ${profile.wakeTime}–${profile.sleepTime}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Profile setup',
                    onPressed: () => _open(context, const ProfileSetupPage()),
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
            const SectionTitle(title: 'Your journey'),
            const SizedBox(height: 12),
            _ProfileLink(
              icon: Icons.workspace_premium_rounded,
              title: 'Rewards',
              subtitle:
                  '$claimedCount of ${RewardCatalog.items.length} badges claimed',
              iconBackground: AppTheme.mint,
              iconForeground: AppTheme.mintInk,
              onTap: () => _open(context, const RewardsPage()),
            ),
            const SizedBox(height: 10),
            _ProfileLink(
              icon: Icons.notifications_active_outlined,
              title: 'Missed alerts',
              subtitle: missedCount == 0
                  ? 'You are all caught up'
                  : '$missedCount ${missedCount == 1 ? 'activity needs' : 'activities need'} a reset',
              iconBackground: AppTheme.peach,
              iconForeground: AppTheme.peachInk,
              onTap: () => _open(context, const MissedAlertsPage()),
            ),
            const SizedBox(height: 22),
            const SectionTitle(title: 'Your preferences'),
            const SizedBox(height: 12),
            _ProfileLink(
              icon: Icons.tune_rounded,
              title: 'Profile setup',
              subtitle:
                  '${profile.notificationsEnabled ? 'Notifications on' : 'Notifications off'} · ${profile.exactAlarmsEnabled ? 'Exact alarms on' : 'Standard alarms'}',
              onTap: () => _open(context, const ProfileSetupPage()),
            ),
            const SizedBox(height: 10),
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
                      onSignOut != null
                          ? 'Your reminders, profile, and proof photos are synced '
                              'with the SelfCareQuest API.'
                          : 'Your profile, reminders, and photos are stored locally '
                              'on this device. You stay in control of your journey.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            if (onSignOut != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await onSignOut!();
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Could not sign out: $error')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
              ),
            ],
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
    this.iconBackground = AppTheme.lavenderSoft,
    this.iconForeground = AppTheme.lavender,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconBackground;
  final Color iconForeground;

  @override
  Widget build(BuildContext context) {
    return SelfcareCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        leading: SoftIcon(
          icon: icon,
          background: iconBackground,
          foreground: iconForeground,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
