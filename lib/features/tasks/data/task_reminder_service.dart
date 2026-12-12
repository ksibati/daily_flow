import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../domain/task.dart';

String taskReminderBody(
  Task task, {
  String? userName,
  bool showPersonalizedContent = false,
}) {
  if (!showPersonalizedContent) return 'لديك مهمة حان موعدها.';
  final name = userName?.trim();
  if (name == null || name.isEmpty) return task.title;
  return 'يا $name، حان موعد: ${task.title}';
}

abstract interface class TaskReminderService {
  bool get isSupported;

  Future<void> initialize();

  Future<bool> requestPermission();

  Future<void> schedule(
    Task task, {
    String? userName,
    bool showPersonalizedContent = false,
  });

  Future<void> cancel(String taskId);
}

class LocalTaskReminderService implements TaskReminderService {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize() async {
    if (!isSupported || _isInitialized) return;

    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));

    await _notifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _isInitialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await initialize();

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidNotifications = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final notificationsGranted =
          await androidNotifications?.requestNotificationsPermission() ?? false;
      if (!notificationsGranted) return false;

      final exactAlarmsAllowed =
          await androidNotifications?.canScheduleExactNotifications() ?? false;
      if (exactAlarmsAllowed) return true;

      return await androidNotifications?.requestExactAlarmsPermission() ??
          false;
    }

    return await _notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  @override
  Future<void> schedule(
    Task task, {
    String? userName,
    bool showPersonalizedContent = false,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('التذكيرات غير مدعومة على هذا الجهاز.');
    }
    if (!_isInitialized) await initialize();
    final dueAt = task.dueAt;
    if (dueAt == null || !task.reminderEnabled || task.isCompleted) {
      await cancel(task.id);
      return;
    }
    if (!dueAt.isAfter(DateTime.now())) {
      await cancel(task.id);
      return;
    }

    await _notifications.zonedSchedule(
      _notificationId(task.id),
      'تذكير بمهمتك',
      taskReminderBody(
        task,
        userName: userName,
        showPersonalizedContent: showPersonalizedContent,
      ),
      timezone.TZDateTime.from(dueAt, timezone.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_flow_task_reminders',
          'تذكيرات المهام',
          channelDescription: 'تنبيهات بمواعيد المهام التي تحددها',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(String taskId) async {
    if (!isSupported || !_isInitialized) return;
    await _notifications.cancel(_notificationId(taskId));
  }

  int _notificationId(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
