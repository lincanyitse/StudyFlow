import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:studyflow/application/services/in_process_reminder_scheduler.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:timezone/timezone.dart' as tz;

/// Schedules one-shot OS notifications while keeping in-process reminders
/// active as a fallback when OS permission is missing or denied.
final class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler({
    required Clock clock,
    required PlatformCapabilities platform,
    FlutterLocalNotificationsPlugin? plugin,
    ReminderExpander expander = const ReminderExpander(),
  }) : _platform = platform,
       _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _expander = expander,
       _inProcess = InProcessReminderScheduler(
         clock: clock,
         platform: platform,
         expander: expander,
       ),
       _clock = clock {
    _forwardSubscription = _inProcess.fires.listen(_fires.add);
  }

  static const windowsGuid = '7f3b2a10-9c4d-4e8a-b6f1-2d5c8a91e0b4';

  final Clock _clock;
  final PlatformCapabilities _platform;
  final FlutterLocalNotificationsPlugin _plugin;
  final ReminderExpander _expander;
  final InProcessReminderScheduler _inProcess;
  final StreamController<ReminderOccurrence> _fires =
      StreamController<ReminderOccurrence>.broadcast();
  late final StreamSubscription<ReminderOccurrence> _forwardSubscription;
  final Map<String, ReminderOccurrence> _byNotificationId = {};

  Future<void>? _initializing;
  var _osReady = false;
  var _disposed = false;
  PermissionState _permission = PermissionState.unknown;
  DeviceReminderState _device = const DeviceReminderState();

  @override
  Stream<ReminderOccurrence> get fires => _fires.stream;

  DeviceReminderState get deviceState => _device;

  @override
  Future<ReminderCapabilities> getCapabilities() async {
    return ReminderCapabilities(platform: _platform, permission: _permission);
  }

  @override
  Future<PermissionState> requestPermission() async {
    if (!_platform.canShowNotifications || kIsWeb) {
      _permission = PermissionState.unsupported;
      return _permission;
    }
    await _ensureInitialized();
    if (!_osReady) {
      _permission = PermissionState.unsupported;
      return _permission;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        _permission = granted == false
            ? PermissionState.denied
            : PermissionState.granted;
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        final granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        _permission = granted == false
            ? PermissionState.denied
            : PermissionState.granted;
      } else {
        // Windows unpackaged toast notifications do not use a runtime prompt.
        _permission = PermissionState.granted;
      }
    } on Object {
      _permission = PermissionState.denied;
    }
    _device = _device.copyWith(permission: _permission);
    return _permission;
  }

  @override
  Future<void> scheduleOneShot(ReminderOccurrence occurrence) async {
    _byNotificationId[occurrence.localNotificationId] = occurrence;
    if (!_osReady || _permission != PermissionState.granted) {
      return;
    }
    try {
      await _plugin.zonedSchedule(
        id: int.parse(occurrence.localNotificationId),
        title: 'StudyFlow 学习提醒',
        body: '到时间学习了，点击查看任务',
        scheduledDate: tz.TZDateTime.from(occurrence.at, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'studyflow_reminders',
            '学习提醒',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
          windows: WindowsNotificationDetails(),
        ),
        // Exact alarms require a restricted Google Play permission; study
        // reminders do not qualify as alarm-clock use cases.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: occurrence.taskId,
      );
    } on Object {
      // OS scheduling failure must not break in-process reminders.
    }
  }

  @override
  Future<void> cancel(String localNotificationId) async {
    _byNotificationId.remove(localNotificationId);
    if (!_osReady) {
      return;
    }
    try {
      await _plugin.cancel(id: int.parse(localNotificationId));
    } on Object {
      // Already dismissed or unsupported on this platform.
    }
  }

  @override
  Future<void> rebuildSchedule(List<ReminderRule> rules) async {
    if (_disposed) {
      return;
    }
    await _inProcess.rebuildSchedule(rules);
    if (!_platform.hasSystemScheduleQueue || kIsWeb) {
      return;
    }
    await _ensureInitialized();
    if (!_osReady) {
      return;
    }
    if (_permission == PermissionState.unknown) {
      _permission = await _checkExistingPermission();
      _device = _device.copyWith(permission: _permission);
    }
    final upcoming = _expander.expand(rules: rules, from: _clock.now());
    final change = planReminders(upcoming: upcoming, device: _device);
    for (final id in change.cancelIds) {
      await cancel(id);
    }
    if (_permission == PermissionState.granted) {
      for (final occurrence in change.schedule) {
        await scheduleOneShot(occurrence);
      }
    }
    _device = applyScheduleChange(_device, change);
  }

  Future<PermissionState> _checkExistingPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final enabled = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled();
        return enabled == false
            ? PermissionState.denied
            : PermissionState.granted;
      }
      return PermissionState.granted;
    } on Object {
      return PermissionState.denied;
    }
  }

  Future<void> _ensureInitialized() {
    return _initializing ??= () async {
      try {
        final settings = InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: const DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          macOS: const DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          windows: const WindowsInitializationSettings(
            appName: 'StudyFlow',
            appUserModelId: 'cn.lincanyitse.studyflow',
            guid: windowsGuid,
            groupName: 'studyflow_reminders',
          ),
        );
        await _plugin.initialize(
          settings: settings,
          onDidReceiveNotificationResponse: (response) {
            final taskId = response.payload;
            if (taskId == null || _disposed) {
              return;
            }
            _fires.add(
              ReminderOccurrence(
                ruleId: '',
                at: _clock.now(),
                taskId: taskId,
                goalId: null,
                localNotificationId: response.id?.toString() ?? '',
              ),
            );
          },
        );
        _osReady = true;
      } on Object {
        _osReady = false;
      }
    }();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _forwardSubscription.cancel();
    await _inProcess.dispose();
    await _fires.close();
  }
}
