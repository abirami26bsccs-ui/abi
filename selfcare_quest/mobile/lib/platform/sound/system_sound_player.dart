import 'package:flutter/services.dart';

class SystemSoundPlayer {
  const SystemSoundPlayer();

  Future<void> playClick({required bool enabled}) {
    if (!enabled) return Future<void>.value();
    return SystemSound.play(SystemSoundType.click);
  }
}
