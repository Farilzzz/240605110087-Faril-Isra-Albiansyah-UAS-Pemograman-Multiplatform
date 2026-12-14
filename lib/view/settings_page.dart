import 'package:aplikasi_gym/service/theme_preference_service.dart';
import '../service/workout_notification_service.dart';
import '../view/schedule/schedule_history_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.service});

  final ThemePreferenceService? service;

  @override
  Widget build(BuildContext context) {
    final preferences = service ?? Get.find<ThemePreferenceService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Tampilan', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Card(
            child: Obx(
              () => SwitchListTile(
                title: const Text('Mode Gelap'),
                subtitle: Text(
                  preferences.isSaving.value
                      ? 'Menyimpan preferensi…'
                      : 'Pilihan tema tersimpan di perangkat',
                ),
                secondary: const Icon(Icons.dark_mode_outlined),
                value: preferences.isDarkMode.value,
                onChanged: preferences.isSaving.value
                    ? null
                    : (value) async {
                        final saved = await preferences.setDarkMode(value);
                        if (!context.mounted) return;
                        if (!saved) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Gagal menyimpan tema. Silakan coba lagi.',
                              ),
                            ),
                          );
                        }
                      },
              ),
            ),
          ),
          Obx(
            () => preferences.loadFailed.value
                ? const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Could not read the saved theme. Using Mode Gelap until a new preference is saved.',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),
          const Text('Preferensi disimpan di perangkat. Beban latihan tetap dalam kilogram.'),
          Card(child: ListTile(leading: const Icon(Icons.notifications_active), title: const Text('Uji Notifikasi — 30 detik'), subtitle: const Text('Menjadwalkan uji sekitar 30 detik; Android dapat menunda alarm inexact. Periksa panel notifikasi.'), onTap: () async {
            String? warning;
            try { warning = await WorkoutNotificationService.instance.testNotification(); }
            catch (_) { warning = 'Notifikasi belum dapat dikirim. Periksa izin dan coba lagi.'; }
            if (context.mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(warning ?? 'Uji tercatat pada pending Android untuk sekitar 30 detik mendatang. Penghemat baterai dapat menunda pengiriman.'))); }
          })),
          const SizedBox(height: 24),
          Text(
            'Pengingat Workout',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.storage_outlined,
                color: Color(0xFF00D7E6),
              ),
              title: const Text('Atur pengingat pada jadwal'),
              subtitle: const Text('Buka jadwal, pilih Edit, aktifkan pengingat lalu tentukan jam.'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Get.to(() => const ScheduleHistoryPage()),
            ),
          ),
        ],
      ),
    );
  }
}
