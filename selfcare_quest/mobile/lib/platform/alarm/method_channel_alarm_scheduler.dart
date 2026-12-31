import 'package:flutter/services.dart';

import '../../features/reminders/domain/alarm_scheduler.dart';
import '../../features/reminders/domain/entities/selfcare_reminder.dart';

class MethodChannelAlarmScheduler implements AlarmScheduler {
  const MethodChannelAlarmScheduler();

  static const _channel = MethodChannel('selfcare_quest/alarms');

  @override
  Future<void> schedule(SelfcareReminder reminder) {
    return _channel.invokeMethod<void>('schedule', {
      'id': reminder.id,
      'title': reminder.title,
      'scheduledAt': reminder.scheduledAt.toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> cancel(String reminderId) {
    return _channel.invokeMethod<void>('cancel', {'id': reminderId});
  }
}
