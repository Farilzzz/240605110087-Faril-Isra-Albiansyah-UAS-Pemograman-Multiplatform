import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'database/database_helper.dart';
import 'service/exercise_api_service.dart';
import 'view/home/home_page.dart';
import 'view/schedule/session_detail_page.dart';
import 'service/workout_notification_service.dart';

// Standalone entry point; local persistence is initialized on demand.
import 'package:aplikasi_gym/service/theme_preference_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final reminders = WorkoutNotificationService.instance;
  DatabaseHelper.reminderService = reminders;
  try {
    await reminders.initialize();
  } catch (error) {
    DatabaseHelper.reminderWarning.value =
        'Pengingat belum tersedia. Jadwal tetap dapat digunakan: $error';
  }
  reminders.onTap = (id) async {
    try {
      final session = await DatabaseHelper.instance.getSessionById(id);
      if (session != null) {
        Get.to(() => SessionDetailPage(sessionId: id));
      } else {
        Get.snackbar('Jadwal tidak ditemukan', 'Jadwal mungkin sudah dihapus.');
      }
    } catch (_) {
      DatabaseHelper.reminderWarning.value =
          'Jadwal belum dapat dibuka. Buka Jadwal & Riwayat dan coba lagi.';
    }
  };
  runApp(const MyApp());
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await reminders.reconcile(await DatabaseHelper.instance.getAllSessions());
    } catch (_) {
      DatabaseHelper.reminderWarning.value =
          'Pengingat belum tersinkron. Periksa izin lalu simpan ulang jadwal.';
    }
    final id = reminders.launchSessionId;
    if (id != null) {
      reminders.launchSessionId = null;
      reminders.onTap?.call(id);
    }
  });
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.themeService,
    this.databaseHelper,
    this.exerciseApiService,
  });

  final ThemePreferenceService? themeService;
  final DatabaseHelper? databaseHelper;
  final ExerciseApiService? exerciseApiService;

  @override
  Widget build(BuildContext context) {
    final theme =
        themeService ??
        (Get.isRegistered<ThemePreferenceService>()
            ? Get.find<ThemePreferenceService>()
            : Get.put<ThemePreferenceService>(
                ThemePreferenceService(),
                permanent: true,
              ));
    if (!Get.isRegistered<ThemePreferenceService>()) {
      Get.put<ThemePreferenceService>(theme, permanent: true);
    }
    return FutureBuilder<bool>(
      future: theme.load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              backgroundColor:
                  ThemeController.darkTheme.scaffoldBackgroundColor,
              body: const Center(child: CircularProgressIndicator()),
            ),
          );
        }
        return Obx(
          () => GetMaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Gym App',
            theme: ThemeController.lightTheme,
            darkTheme: ThemeController.darkTheme,
            themeMode: theme.isDarkMode.value
                ? ThemeMode.dark
                : ThemeMode.light,
            home: HomePage(
              databaseHelper: databaseHelper,
              exerciseApiService: exerciseApiService,
            ),
          ),
        );
      },
    );
  }
}
