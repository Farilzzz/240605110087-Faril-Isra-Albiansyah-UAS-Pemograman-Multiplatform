# Laporan pengembangan GET FIT GYM

UAS Pemrograman Multiplatform · Kelas A
Faril Isra Albiansyah · NIM 240605110087
Teknik Informatika · UIN Maulana Malik Ibrahim Malang · 2026

Dokumen ini adalah bahan laporan. Cover PDF akhir perlu memuat logo fakultas. Screenshot harus berasal dari aplikasi yang dijalankan, diberi nomor dan keterangan. Hasil pengujian HP perlu dilengkapi sebelum dokumen diekspor ke PDF dan diunggah ke Google Drive dengan akses publik Viewer.

## BAB I. PENDAHULUAN

### 1.1. Latar Belakang dan Gambaran Aplikasi

Pengguna gym membutuhkan daftar gerakan, rencana latihan, dan catatan hasil yang dapat dibuka kembali. GET FIT GYM pada UTS menyediakan katalog latihan, jadwal dan pencatatan lokal. UAS melanjutkan fungsi tersebut dengan pengingat jadwal melalui notifikasi lokal Android.

Revisi ini memperjelas hubungan antara rencana dan hasil latihan. Jadwal merupakan rencana yang dapat digunakan berulang kali. Sesi merupakan satu pelaksanaan workout. Riwayat menyimpan hasil sesi yang selesai. Pemisahan ini mencegah pengguna kehilangan jadwal setelah menyelesaikan latihan.

### 1.2. Fitur Aplikasi

Fungsi UTS yang dipertahankan meliputi katalog ExerciseDB, pencarian dan filter, GIF/instruksi jika tersedia, target latihan, riwayat lokal, serta tema terang dan gelap. Tambahan UAS adalah pengingat notifikasi yang terhubung dengan jadwal. Revisi juga menyediakan refresh katalog dan menyederhanakan detail serta aktivitas workout menjadi satu halaman.

## BAB II. PEMBAHASAN

### 2.1. Desain Antarmuka Pengguna

List Latihan menampilkan pencarian, kategori, dan tombol Refresh. Judul halaman tidak lagi memakai ALL, karena judul tersebut tidak menjelaskan kategori yang sedang dipilih. Refresh menggunakan filter aktif dan menampilkan loading. Jika permintaan gagal, pengguna mendapat pesan error dan dapat mencoba kembali tanpa kehilangan daftar yang masih tersedia.

Jadwal dan Riwayat dipisahkan secara logis. Halaman workout menyediakan daftar gerakan sebelum mulai, timer, jeda/lanjut, checklist, progres, dan penyelesaian. Detail gerakan menggunakan bottom sheet agar pengguna tidak perlu keluar dari workout. Light/Dark Mode tetap tersedia.

Gambar yang perlu dilengkapi: (1) List Latihan beserta refresh, (2) jadwal dan form pengingat, (3) workout aktif dan detail gerakan, (4) hasil riwayat, (5) pengaturan serta notifikasi sistem. Belum ada screenshot baru yang dinyatakan sebagai bukti pada dokumen ini.

### 2.2. Persiapan Project dan Package

Kode utama berada di `lib/model`, `lib/view`, `lib/service`, dan `lib/database`. Pengujian otomatis berada di `test`. Konfigurasi Android terdapat di `android`.

Package `http` digunakan untuk API, `sqflite` dan `path` untuk database lokal, serta `shared_preferences` untuk tema. `flutter_local_notifications` 18.0.1 menangani notifikasi, sedangkan `timezone` 0.9.4 membantu penjadwalan waktu lokal. Versi dependency dikunci melalui `pubspec.lock`.

Android menggunakan POST_NOTIFICATIONS dan RECEIVE_BOOT_COMPLETED beserta receiver alarm/boot. Aplikasi tidak meminta izin exact alarm dan tidak menambahkan kamera, galeri atau lokasi.

### 2.3. Implementasi Device Capabilities

Implementasi terdapat di `lib/service/workout_notification_service.dart`. Pengingat memakai nama workout dan ID yang berhubungan dengan data SQLite. Pembaruan pengingat menggunakan ID yang sama agar tidak membuat alarm ganda.

```dart
androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle
```

Mode tersebut mengizinkan Android menunda alarm berdasarkan kebijakan baterai. Penyimpanan jadwal tidak dibatalkan hanya karena izin notifikasi ditolak atau plugin gagal. Status izin, channel, waktu pengingat, dan pending notification diperiksa untuk memberi penjelasan kepada pengguna. Tes notifikasi menggunakan penjadwalan, bukan sekadar menampilkan pesan dalam aplikasi.

Force Stop dapat memblokir alarm sampai aplikasi dibuka kembali. Pendaftaran pending notification tidak membuktikan pengiriman fisik; keduanya diuji terpisah.

### 2.4. Implementasi Asynchronous Programming

API, SQLite, SharedPreferences, dan notifikasi menggunakan `Future`, `async`, dan `await`. Antarmuka menunjukkan proses yang sedang berlangsung dan menangani error tanpa menganggap operasi selalu berhasil. Refresh katalog membatasi request berulang, menggunakan filter aktif, dan memulai pagination dari awal.

Timer menyimpan durasi terakumulasi dan timestamp interval berjalan. Saat aplikasi dibuka kembali, selisih waktu dihitung dari timestamp tersebut. Jeda eksplisit mengakhiri interval berjalan. Mekanisme ini tidak mengharuskan timer Dart tetap hidup saat proses aplikasi ditutup. Perubahan jam perangkat tetap dapat memengaruhi durasi; selisih negatif dibatasi ke nol.

### 2.5. Implementasi Data Persistence

SharedPreferences menyimpan pilihan tema pada key `getfit_theme_is_dark`. SQLite menyimpan jadwal, gerakan, hasil latihan lokal dan progres workout. Database yang sama tetap digunakan; tidak ditambahkan database khusus refresh.

Progres terdiri dari durasi, waktu mulai interval, status berjalan/jeda, dan checklist set. Hanya write yang sudah berhasil sebelum aplikasi berhenti yang dapat dipulihkan. Backup source tidak mencadangkan database sandbox perangkat.

SQLite dinaikkan dari versi 6 ke versi 7 dengan dua kolom: `schedule_origin_id` untuk menghubungkan sesi aktual ke rencana, dan `consumed_reminder_at` untuk menandai pengingat sekali pakai yang sudah digunakan. Tidak ada tabel atau database baru. Rencana memakai status planned, pelaksanaan memakai active, dan hasil memakai completed. Riwayat adalah tampilan hasil completed, bukan status tambahan.

Saat mulai, aplikasi membuat snapshot gerakan dengan ID sesi baru. Penyelesaian menyimpan hasil tanpa mengubah rencana menjadi completed. Snapshot sesi tidak ikut berubah saat rencana diedit. Jika sesi lama belum selesai, pengguna dapat melanjutkan atau membuat sesi baru dengan konfirmasi; sesi sebelumnya tetap tersimpan dan dapat ditemukan pada daftar sesi tertunda.

Migrasi mempertahankan ID gerakan dan progres sesi lama yang belum selesai. Rencana yang dapat digunakan ulang dibuat sebagai salinan, sedangkan progres tetap terhubung ke ID asal. Data hasil lama tidak dihapus. Penanda consumed mencegah rekonsiliasi menghidupkan kembali alarm yang sudah dibatalkan saat penyelesaian, sementara waktu pengingat baru pada rencana tetap dapat dijadwalkan.

#### Perbandingan dengan UAS Mobile Programming

Source pembanding dapat diakses di proyek lokal UAS Mobile Programming. `lib/model/schedule.dart` menyimpan rencana berulang, sedangkan `lib/model/workout_session_draft.dart` menyimpan sesi tertunda dengan `scheduleId` dan snapshot gerakan. `lib/view/workout/workout_session_launcher.dart` menyediakan pilihan lanjutkan, batal, atau buang draft dengan konfirmasi. `lib/controller/workout_log_controller.dart` menggunakan identitas sesi stabil untuk penyimpanan hasil.

Sebelum revisi, Multiplatform memakai `WorkoutSession` berstatus planned/completed untuk rencana sekaligus hasil. Progres dihubungkan ke ID tersebut. Konsep yang diambil dari pembanding adalah pemisahan rencana dari pelaksanaan dan hasil, serta konfirmasi sebelum mengganti sesi tertunda. Arsitektur repository, autentikasi, dan fitur Firebase pembanding tidak disalin. Repetisi dan beban pada Multiplatform tetap merupakan target; checklist menunjukkan set yang ditandai selesai, bukan bukti pengukuran beban aktual.

### 2.6. Pengujian dan Hasil Implementasi

Ketentuan dosen dibaca dari `UAS Pemrograman Multiplatform.pdf` sebanyak tujuh halaman. Ruang lingkupnya mencakup kelanjutan UTS, asynchronous programming, dua persistence, satu capability yang relevan, permission, UI, pengujian, dan laporan PDF.

Verifikasi dijalankan dari folder kerja repository UAS, setelah integrasi kode selesai.

| Aspek | Langkah pengujian | Hasil yang diharapkan | Hasil aktual |
| --- | --- | --- | --- |
| Dependency | `flutter pub get` | Dependency terpasang | Percobaan akhir exit 0; percobaan awal exit 1 karena symlink Windows |
| Analisis statis | `flutter analyze` | Tidak ada error, warning, atau info | No issues found |
| Regresi otomatis | `flutter test` | Seluruh suite lulus | 238 tes lulus |
| APK Android | `flutter build apk --debug` | APK tersedia | Berhasil, exit 0 |
| Refresh API | Widget test dengan respons terkontrol | Retry setelah gagal, filter bertahan, cursor direset, data lama aman | Lulus dalam suite otomatis; layanan nyata dan HP belum diuji pada revisi ini |
| Jadwal dan sesi | Tes reusable schedule, snapshot dan UI | Rencana tetap ada; sesi baru tidak menimpa hasil lama | Lulus dalam suite otomatis |
| Timer dan checklist | Tes clock/progress, pause/resume, reload | Timestamp dan checklist dipulihkan sesuai data tersimpan | Lulus dalam suite otomatis; restart proses Android masih perlu diuji |
| Detail dan tampilan | Widget test detail, viewport kecil, skala teks dan keyboard | Rincian tersedia dan tidak overflow pada matriks tes | Lulus dalam suite otomatis; inspeksi visual HP belum dilakukan |
| SQLite dan preferensi | Tes kontrak database, migrasi dan SharedPreferences | Data dibaca/ditulis dan migrasi tidak menghapus progres | Lulus dalam suite otomatis; database sandbox HP belum diuji pada revisi ini |
| Notifikasi | Tes kebijakan, permission dan integrasi adapter | Penolakan izin serta pembatalan ditangani | Lulus dalam suite otomatis; penerimaan fisik belum diuji pada revisi ini |

APK berada di `build/app/outputs/flutter-apk/app-debug.apk`, berukuran 180515853 byte. SHA-256: `b599c4789f8d6476c5bc73bc2ce3a5d2d2b6e4435665de689e85557584bc313e`.

Build memberi warning bahwa dukungan versi Gradle 8.14.0, AGP 8.11.1, dan Kotlin 2.2.20 akan dihentikan pada Flutter mendatang. Ada warning perbedaan versi pembaca SDK XML. Toolchain tidak di-upgrade besar karena bukan cakupan revisi dan build saat ini berhasil. Informasi package yang lebih baru bukan hasil audit kerentanan.

Panduan dan tabel pengujian HP tersedia di `UAS_MANUAL_TEST.md`. Pengembang melaporkan notifikasi dan jadwal versi sebelumnya bekerja di Android. Pernyataan itu tidak digunakan sebagai bukti bahwa revisi terbaru sudah diuji di HP. Tidak dibuat screenshot atau hasil pengujian perangkat sintetis.

## BAB III. PENUTUP

### 3.1. Kesimpulan

Pengembangan mempertahankan tujuan aplikasi UTS dan menggunakan notifikasi lokal sebagai capability UAS. Revisi difokuskan pada refresh katalog, pemakaian ulang jadwal, dan kejelasan alur workout. Kesiapan akhir ditentukan oleh hasil verifikasi source dan pengujian perangkat, bukan hanya keberhasilan build.

### 3.2. Saran

Uji ulang alur latihan, pemulihan progres, izin notifikasi, pengiriman background, dan persistensi setelah restart pada Android target. Lengkapi screenshot asli serta hasil aktual sebelum mengumpulkan laporan. Periksa akses repository dan Google Drive tanpa login.

## DAFTAR PUSTAKA

- Flutter. Dokumentasi Flutter. https://docs.flutter.dev/
- Dart. Asynchronous programming. https://dart.dev/libraries/async/async-await
- flutter_local_notifications. https://pub.dev/packages/flutter_local_notifications/versions/18.0.1
- sqflite. https://pub.dev/packages/sqflite
- shared_preferences. https://pub.dev/packages/shared_preferences
- timezone. https://pub.dev/packages/timezone
- Android. Notification runtime permission. https://developer.android.com/develop/ui/views/notifications/notification-permission
- ExerciseDB OSS. https://oss.exercisedb.dev/
