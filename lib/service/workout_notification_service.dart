import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import '../model/workout_session.dart';
import 'workout_reminder.dart';

class WorkoutNotificationService implements WorkoutReminder {
  WorkoutNotificationService._();
  static final instance = WorkoutNotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;
  Future<void> _tail = Future.value();
  void Function(int)? onTap;
  int? launchSessionId;
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> initialize() async {
    if (!supported) return;
    try {
      await (_initializing ??= _init());
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<void> _zone() async {
    final name = await const MethodChannel(
      'getfit/device_timezone',
    ).invokeMethod<String>('getTimeZone');
    if (name == null) throw StateError('Zona waktu perangkat belum tersedia.');
    tz.setLocalLocation(tz.getLocation(name));
  }

  Future<void> _init() async {
    data.initializeTimeZones();
    await _zone();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_workout'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = parsePayload(response.payload);
        if (id != null) onTap?.call(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      launchSessionId = parsePayload(launch?.notificationResponse?.payload);
    }
  }

  static int? parsePayload(String? value) {
    if (value == null || !value.startsWith('workout:')) return null;
    final id = int.tryParse(value.substring(8));
    return id != null && id > 0 && id <= 2147483647 ? id : null;
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await initialize();
    return await _android!.requestNotificationsPermission() ?? false;
  }

  Future<T> _serial<T>(Future<T> Function() action) {
    final task = _tail.then((_) => action());
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  static DateTime? reminderDate(WorkoutSession session, DateTime now) {
    final date = DateTime.tryParse(session.reminderAt ?? '');
    if (!session.isPlanned ||
        !session.reminderEnabled ||
        date == null ||
        !date.isAfter(now)) {
      return null;
    }
    return date;
  }

  @override
  Future<String?> sync(
    WorkoutSession session, {
    bool requestPermission = false,
  }) => _serial(() async {
    if (!supported) {
      return session.reminderEnabled
          ? 'Jadwal tersimpan. Pengingat sistem hanya didukung pada Android.'
          : null;
    }
    await initialize();
    final id = session.id;
    if (id == null || id <= 0 || id > 2147483647) {
      return 'Jadwal belum memiliki identitas notifikasi yang valid.';
    }
    await _plugin.cancel(id);
    if (!session.reminderEnabled || !session.isPlanned) return null;
    final allowed = requestPermission
        ? await this.requestPermission()
        : await _android!.areNotificationsEnabled() ?? false;
    if (!allowed) {
      return 'Jadwal tersimpan, tetapi izin notifikasi belum diberikan. Aktifkan izin notifikasi di pengaturan Android lalu simpan ulang pengingat.';
    }
    await _zone();
    final date = reminderDate(session, DateTime.now());
    if (date == null) {
      return 'Jadwal tersimpan. Waktu pengingat telah lewat atau tidak valid; pilih waktu mendatang untuk menjadwalkan ulang.';
    }
    await _plugin.zonedSchedule(
      id,
      'Waktunya Workout!',
      'Jadwal latihan "${session.title}" kamu sudah waktunya dimulai.',
      tz.TZDateTime.from(date, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'getfit_local_workout',
          'Pengingat workout',
          channelDescription: 'Pengingat jadwal latihan lokal',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_workout',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'workout:$id',
    );
    return null;
  });
  @override
  Future<void> cancel(int id) => _serial(() async {
    if (!supported) return;
    await initialize();
    await _plugin.cancel(id);
  });
  Future<String?> testNotification() async {
    if (!supported) return 'Notifikasi sistem tersedia pada Android.';
    if (!await requestPermission()) return 'Izin notifikasi ditolak. Jadwal tetap dapat digunakan; izinkan notifikasi melalui Pengaturan Android.';
    await _plugin.show(2147483646, 'Waktunya Workout!', 'Notifikasi pengujian GET FIT GYM berhasil dikirim ke sistem Android.', const NotificationDetails(android: AndroidNotificationDetails('getfit_local_workout', 'Pengingat workout', importance: Importance.high, priority: Priority.high, icon: 'ic_stat_workout')));
    return null;
  }

  Future<void> reconcile(List<WorkoutSession> sessions) async {
    if (!supported) return;
    await initialize();
    final ids = sessions.where((s) => s.id != null).map((s) => s.id).toSet();
    for (final pending in await _plugin.pendingNotificationRequests()) {
      final id = parsePayload(pending.payload);
      if (id != null && !ids.contains(id)) await cancel(id);
    }
    for (final session in sessions) {
      await sync(session);
    }
  }
}
