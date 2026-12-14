# Bahan laporan UAS Pemrograman Multiplatform

## Revisi Detail Workout dan diagnosis pengingat
Sumber utama revisi: C:/Users/Acer/Documents/Semester 5/Multiplatform/aplikasi_gym. Folder UAS-Multiplatform-GET-FIT-GYM adalah salinan berbeda tanpa dependency notifikasi pada audit; jangan menggunakannya sebagai source build ini. Git publikasi berada di C:/Users/Acer/getfit-uas-publication/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform.

Detail Workout menggabungkan timer/checklist dan informasi sesi tanpa route workout tambahan. Detail gerakan dibuka pada bottom sheet. Timer menyimpan accumulated elapsed_seconds, run_started_at UTC, progress_status di SQLite versi6. Running terus dihitung di background/keluarhalaman; pause eksplisit menghentikan interval. Negative delta perubahanjam dijepit0; perubahanjam maju dapat meningkatkan durasi, bukan jammonotoniklintasreboot. Hanya simpanan yang berhasil diakui bertahan setelah crash. Migrasi4->6 membuat tabelprogress;5->6 menambah2kolom, tidak menghapus data.

Pengingat: detailbooleanlama bukanbuktiOSschedule. Kini inspectStatus memeriksa izin,channelblocked,pending/error/waktulewat. UjiNotifikasi memakai zonedSchedule30detik + pemeriksaanpending, bukan showlangsung. InexactAllowWhileIdle dapat terlambat dan tidak menjamin30detik tepat. Tidak meminta exactalarm. Rekonsiliasi tidak membatalkan alarmoverdueyangmasihpending. Ini memperbaiki jalurkegagalan kode, bukan buktipenyebabPushDay16.00diHP. Logperangkat belum tersedia; notifikasi fisik tetapBELUMterverifikasi.

Cara uji: Pengaturan -> Uji Notifikasi30detik -> izinkan -> pastikan pesantercatatpending -> Home/lockscreen -> tunggu (dapatditundaDoze). Bedakan swiperecents danForceStop. Untuk timer: MulaiWorkouts -> tunggu -> Home/tutupnormal -> bukaDetailWorkout -> waktu bertambah -> Jeda -> tunggu -> tidakbertambah -> lanjut -> selesaikandengan konfirmasi -> sejarahreadonly. Jangan uninstallaplikasidatapribadi; applicationId sama dengan projectgymlain.

Verifikasi revisiterakhir: flutterpubgetexit0,flutteranalyzeNoissuesfound,223tests passed,flutterbuildapkdebugberhasil. WarningtoolchainGradle/AGP/Kotlinmendatang tetapada. Pengujianotomatis bukan buktipenerimaannotifikasifisik. Tidak ada screenshot dibuat.


Faril Isra Albiansyah — 240605110087 — Kelas A

## BAB I PENDAHULUAN
### 1.1 Latar Belakang dan Gambaran Aplikasi
GET FIT GYM melanjutkan katalog latihan dan perencanaan sesi dari UTS. Penambahan UAS difokuskan pada satu kemampuan perangkat: notifikasi lokal Android untuk mengingatkan jadwal yang disimpan di SQLite. Tidak menambahkan kamera, galeri atau lokasi.
### 1.2 Fitur Aplikasi
Katalog ExerciseDB, pencarian/filter, GIF/instruksi, jadwal multi-gerakan, set/repetisi/berat/catatan, riwayat, tema gelap/terang dipertahankan. Pengingat opsional ditambahkan pada form jadwal, bukan halaman terpisah.

## BAB II PEMBAHASAN
### 2.1 Desain Antarmuka Pengguna
Form jadwal menyediakan switch pengingat dan pemilih jam. Tanggal mengikuti jadwal. Penolakan izin dijelaskan tanpa menonaktifkan fungsi penyimpanan jadwal. Detail dan daftar menunjukkan konfigurasi pengingat, bukan jaminan alarm sudah terkirim. Warna catatan yang relevan disesuaikan dengan tema.
### 2.2 Persiapan Project dan Package
Flutter/Dart, GetX, HTTP, sqflite, path dan SharedPreferences tetap dipakai. Tambahan flutter_local_notifications18.0.1, timezone0.9.4, coreLibraryDesugaring2.1.4. Android POST_NOTIFICATIONS dan RECEIVE_BOOT_COMPLETED; receiver alarm/boot disiapkan. Tidak meminta SCHEDULE_EXACT_ALARM atau USE_EXACT_ALARM.
### 2.3 Implementasi Device Capabilities
Kode asli lengkap: lib/service/workout_notification_service.dart. Potongan:

    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle
    payload: 'workout:$id'

ID notifikasi memakai ID sesi SQLite, dibatalkan sebelum dijadwalkan ulang sehingga edit tidak menambah ID ganda. Isi pesan memakai session.title aktual. Penjadwalan one-shot pada tanggal/jam mendatang; sesi selesai/nonaktif tidak dijadwalkan. MethodChannel getfit/device_timezone membaca TimeZone.getDefault().id dari Android, lalu timezone mengatur lokasi lokal. Boot receiver plugin memulihkan jadwal yang tersimpan plugin sesuai batas Android. Force Stop dapat memblokir alarm sampai aplikasi dibuka kembali.
### 2.4 Implementasi Asynchronous Programming
Future/async/await dipertahankan untuk API, SQLite, preferensi dan plugin notifikasi. Queue Future menyerialkan operasi alarm. Database caching memakai pending open Future untuk mencegah inisialisasi paralel. Startup menangani kegagalan notifikasi tanpa mencegah runApp; tap mencari ID SQLite sebelum navigasi.
### 2.5 Implementasi Data Persistence
SharedPreferences tetap menyimpan getfit_theme_is_dark. SQLite local_workout_database.db versi4 mempertahankan local_workout_logs, workout_sessions, workout_exercises. Migrasi menambah reminder_enabled INTEGER NOT NULL DEFAULT0 dan reminder_at TEXT dengan ALTER TABLE, tanpa drop tabel. Data lama default pengingat mati. Database commit mendahului sinkronisasi notifikasi; kegagalan alarm dilaporkan sebagai warning, bukan klaim penyimpanan database gagal. Source backup bukan backup sandbox database HP.
### 2.6 Pengujian dan Hasil Implementasi
- flutter analyze: No issues found.
- flutter test: 210 tests passed pada suite terakhir.
- flutter build apk --debug: berhasil. APK build/app/outputs/flutter-apk/app-debug.apk,198480525bytes;SHA256 b1edfd0710fcae1671db4b88818131757aa6d48f9ab4adf7d3900ff95eaa132b.
- flutter pub get mengambil dependency tetapi exit dengan kebutuhan symlink/DeveloperModeWindows. Android build terpisah berhasil; ini bukan keberhasilan setup semua platform desktop.
- Warning build: Gradle8.14/AGP8.11.1/Kotlin2.2.20 akan tidak didukung Flutter mendatang; tidak meng-upgrade besar karena build saat ini berhasil.
- Tes mencakup model/migrasi, kontrakCRUD, tema, offlineerrorAPI, UIresponsive, izin ditolak, waktu pengingat, cancellationintegration. Adapter plugin dan sistem Android perlu pemeriksaan perangkat.
- Probe API langsung dari Python menerima403. Jangan menyatakan akses ExerciseDB perangkat sudah berhasil pada sesi ini.
- Background, aplikasi ditutup, reboot, ketuk notifikasi dan persistensi nyata pada HP: BELUM DIUJI. Ikuti UAS_MANUAL_TEST.md dan isi hasil nyata/screenshot sendiri. Tidak ada screenshot baru dibuat.

## BAB III PENUTUP
### 3.1 Kesimpulan
Source UAS menambahkan notifikasi terintegrasi tanpa mengganti fungsi katalog, asynchronous atau dua persistence. Analyzer, suite otomatis dan build berhasil; penerimaan notifikasi fisik tetap menunggu verifikasi perangkat.
### 3.2 Saran
Uji izin, Doze, reboot dan timezone pada Android target. Pertahankan backup sebelum instalasi karena applicationId sama dengan project gym lain. Validasi kondisi layanan API sebelum presentasi.

## DAFTAR PUSTAKA
Flutter: https://docs.flutter.dev/
flutter_local_notifications: https://pub.dev/packages/flutter_local_notifications/versions/18.0.1
sqflite: https://pub.dev/packages/sqflite
SharedPreferences: https://pub.dev/packages/shared_preferences
timezone: https://pub.dev/packages/timezone
Android notification permission: https://developer.android.com/develop/ui/views/notifications/notification-permission
ExerciseDB OSS: https://oss.exercisedb.dev/
Referensi adalah dokumentasi teknis; tidak mengarang sitasi akademik atau hasil perangkat.
