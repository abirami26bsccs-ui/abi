import 'package:flutter/services.dart';

import '../../features/reminders/domain/alarm_scheduler.dart';
import '../../features/reminders/domain/entities/selfcare_reminder.dart';
import 'alarm_channel_contract.dart';

class MethodChannelAlarmScheduler implements AlarmScheduler {
  const MethodChannelAlarmScheduler();

  static const _channel = MethodChannel(AlarmChannelContract.channelName);

  @override
  Future<void> schedule(SelfcareReminder reminder) {
    return _channel.invokeMethod<void>(AlarmChannelContract.scheduleMethod, {
      AlarmChannelContract.idArg: reminder.id,
      AlarmChannelContract.titleArg: reminder.title,
      AlarmChannelContract.scheduledAtArg:
          reminder.scheduledAt.toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> cancel(String reminderId) {
    return _channel.invokeMethod<void>(AlarmChannelContract.cancelMethod, {
      AlarmChannelContract.idArg: reminderId,
    });
  }
}
