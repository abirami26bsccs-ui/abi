import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../../platform/sound/system_sound_player.dart';

class SoundSettingsPage extends StatelessWidget {
  const SoundSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final enabled = controller.snapshot.soundsEnabled;

    return Scaffold(
      appBar: AppBar(title: const Text('Sound settings')),
      body: ResponsiveContent(
        applyTopSafeArea: false,
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Make it feel like yours',
              title: 'Sound settings',
              subtitle: 'Choose whether small moments make a sound.',
            ),
            const SizedBox(height: 20),
            SelfcareCard(
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: enabled,
                activeColor: AppTheme.lavender,
                title: const Text('Sound effects'),
                subtitle: const Text(
                  'Play a system sound when you complete an activity or preview it.',
                ),
                onChanged: (value) async {
                  try {
                    await context
                        .read<SelfcareController>()
                        .setSoundsEnabled(value);
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Could not save setting: $error')),
                      );
                    }
                  }
                },
              ),
            ),
            const SizedBox(height: 12),
            SelfcareCard(
              color: AppTheme.lavenderSoft,
              child: Row(
                children: [
                  const SoftIcon(
                    icon: Icons.graphic_eq_rounded,
                    background: Colors.white,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preview a sound',
                          style: TextStyle(
                            color: AppTheme.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Uses your device’s system sound.',
                          style: TextStyle(color: AppTheme.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Play preview',
                    onPressed: () => _preview(context, enabled),
                    icon: const Icon(Icons.play_arrow_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.lavender,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Your preference is saved to your account. Reminder alarms are '
              'managed separately from sound effects.',
              style: TextStyle(color: AppTheme.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _preview(BuildContext context, bool enabled) async {
    if (!enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Turn on sound effects to preview the system sound.'),
        ),
      );
      return;
    }
    try {
      await const SystemSoundPlayer().playClick(enabled: true);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not play preview sound: $error')),
        );
      }
    }
  }
}
