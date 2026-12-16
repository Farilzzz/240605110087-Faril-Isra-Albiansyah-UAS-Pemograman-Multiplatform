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
  final Map<int, String> _failures = {};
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
    await _android!.createNotificationChannel(
      const AndroidNotificationChannel(
        'getfit_local_workout',
        'Pengingat workout',
        description: 'Pengingat jadwal latihan lokal',
        importance: Importance.high,
      ),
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
        session.reminderConsumed ||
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
    if (!session.reminderEnabled ||
        !session.isPlanned ||
        session.reminderConsumed) {
      await _plugin.cancel(id);
      return null;
    }
    // Do not cancel an overdue inexact alarm that Android has not delivered yet.
    final alreadyPending = await _plugin.pendingNotificationRequests();
    if (reminderDate(session, DateTime.now()) == null &&
        alreadyPending.any((p) => p.id == id)) {
      return null;
    }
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
    await _plugin.cancel(id);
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
    final pending = await _plugin.pendingNotificationRequests();
    if (!pending.any((item) => item.id == id)) {
      _failures[id] =
          'Pengingat gagal: Android tidak mencatat alarm sebagai pending. Simpan ulang dan periksa pengaturan aplikasi.';
      return _failures[id];
    }
    _failures.remove(id);
    return null;
  });
  @override
  Future<void> cancel(int id) => _serial(() async {
    if (!supported) return;
    await initialize();
    await _plugin.cancel(id);
  });
  Future<String> inspectStatus(WorkoutSession session) async {
    if (session.reminderConsumed) {
      return 'Pengingat sudah digunakan untuk sesi selesai. Atur waktu baru untuk latihan berikutnya.';
    }
    if (!session.reminderEnabled) return 'Pengingat dinonaktifkan';
    if (!session.isPlanned) {
      return 'Pengingat tidak berlaku: workout sudah selesai';
    }
    if (!supported) {
      return 'Pengingat belum tersedia: hanya didukung pada Android';
    }
    try {
      await initialize();
      if (!(await _android!.areNotificationsEnabled() ?? false)) {
        return 'Pengingat belum mendapat izin notifikasi';
      }
      final channels = await _android!.getNotificationChannels();
      if (channels?.any(
            (c) =>
                c.id == 'getfit_local_workout' &&
                c.importance == Importance.none,
          ) ==
          true) {
        return 'Channel pengingat diblokir. Aktifkan Pengingat workout di pengaturan notifikasi Android.';
      }
      if (_failures.containsKey(session.id)) return _failures[session.id]!;
      final pending = await _plugin.pendingNotificationRequests();
      if (pending.any((p) => p.id == session.id)) {
        return 'Berhasil didaftarkan pada Android. Waktu kirim dapat tertunda oleh penghemat baterai; status pending bukan bukti sudah diterima.';
      }
      if (reminderDate(session, DateTime.now()) == null) {
        return 'Pengingat sudah lewat atau tidak berlaku; tidak ada alarm pending';
      }
      return 'Pengingat belum terdaftar / gagal dijadwalkan. Edit lalu simpan ulang pengingat dan periksa izin.';
    } catch (error) {
      return 'Gagal memeriksa penjadwalan: $error';
    }
  }

  Future<String?> testNotification() async {
    if (!supported) return 'Notifikasi sistem tersedia pada Android.';
    try {
      if (!await requestPermission()) {
        return 'Izin notifikasi ditolak. Jadwal tetap dapat digunakan; izinkan notifikasi melalui Pengaturan Android.';
      }
      await _zone();
      const id = 2147483646;
      await _plugin.cancel(id);
      await _plugin.zonedSchedule(
        id,
        'Uji Notifikasi Workout',
        'Notifikasi uji terjadwal GET FIT GYM. Ini bukan jadwal workout.',
        tz.TZDateTime.now(tz.local).add(const Duration(seconds: 30)),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'getfit_local_workout',
            'Pengingat workout',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_workout',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'test:workout',
      );
      final pending = await _plugin.pendingNotificationRequests();
      if (!pending.any((p) => p.id == id)) {
        return 'Uji gagal: notifikasi tidak tercatat pada daftar pending Android.';
      }
      return null;
    } catch (error) {
      return 'Gagal menjadwalkan notifikasi uji: $error';
    }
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
