# GET FIT GYM — UAS Pemrograman Multiplatform

Nama: Faril Isra Albiansyah
NIM: 240605110087
Kelas: A

Aplikasi Flutter untuk katalog latihan gym, jadwal multi-gerakan dan riwayat latihan lokal. Ini kelanjutan aplikasi UTS, bukan aplikasi baru dari nol.

## Kelanjutan UTS ke UAS

UTS mempertahankan ExerciseDB OSS API, pencarian/filter, detail GIF dan instruksi, jadwal dengan set/repetisi/berat/catatan, riwayat SQLite serta tema Dark/Light tersimpan di SharedPreferences. Pengambilan API dan operasi persistence menggunakan Future/async/await.

UAS menambahkan satu device capability: notifikasi lokal Android. Pengingat opsional menyatu pada form jadwal; edit memperbarui notifikasi dengan ID yang sama, sedangkan menonaktifkan, menghapus atau menyelesaikan jadwal membatalkannya. Isi pesan memakai nama jadwal aktual. Izin ditolak tidak menghalangi penyimpanan jadwal. SQLite versi4 menambah konfigurasi pengingat dengan migrasi aditif tanpa menghapus data lama.

Tidak memakai Firebase sebagai database aktif. Katalog dan GIF baru membutuhkan internet; penyimpanan jadwal, riwayat dan preferensi bersifat lokal.

## Teknologi
Flutter/Dart (Dart ^3.10.1), GetX, HTTP, ExerciseDB OSS API, sqflite, path, SharedPreferences, flutter_local_notifications18.0.1 dan timezone0.9.4. Notifikasi memakai inexactAllowWhileIdle tanpa izin exact alarm; waktu pengiriman dapat dipengaruhi penghemat baterai Android.

## Menjalankan
Siapkan Flutter SDK yang sesuai, Android SDK/JDK, perangkat atau emulator Android dan internet untuk dependency/API.

```bash
git clone https://github.com/Farilzzz/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform.git
cd 240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform
flutter pub get
flutter run
```

Windows mungkin memerlukan Developer Mode untuk symlink plugin. Application ID com.example.aplikasi_gym sama dengan beberapa project gym lain: jangan menginstal di atas aplikasi berisi data penting tanpa backup.

## Pengujian
Verifikasi source UAS terakhir: flutter analyze tanpa issue,210pengujian otomatis lulus, APK debug berhasil dibangun. Notifikasi fisik/background/reboot/ketukan notifikasi belum diverifikasi pada perangkat. Force Stop dapat memblokir alarm sampai aplikasi dibuka kembali. Tidak ada klaim seluruh platform sudah diuji.

```bash
flutter analyze
flutter test
flutter build apk --debug
```

Panduan HP: docs/UAS_MANUAL_TEST.md. Bahan laporan implementasi: docs/UAS_TECHNICAL_REPORT.md. Tidak ada screenshot atau hasil pengujian perangkat yang direkayasa.

Repository UTS referensi: https://github.com/Farilzzz/UTS-Pemrograman-Multiplatform-GET-FIT-GYM
Repository ini berisi snapshot source UAS dengan root commit baru, bukan salinan riwayat Git UTS. Repository UTS tidak diubah. Build/cache, database runtime dan konfigurasi lokal tidak dipublikasikan.

## Penyempurnaan workout tracker

- Pengaturan menyediakan Tes notifikasi sistem Android dan akses pengingat jadwal. Menu teknis Data Persistence (UTS) dihapus dari tampilan, tanpa menghapus data lokal lama.
- Detail jadwal menyediakan Mulai/Lanjutkan Workout dengan timer aktif, jeda, checklist set dan penyimpanan progres SQLite. Waktu background dijeda; pemulihan memakai snapshot terakhir yang berhasil disimpan, bukan jaminan pemulihan setelah crash mendadak.
- Gerakan jadwal dapat diketuk untuk rincian lokal dan GIF/instruksi API berdasarkan ID latihan. Jika offline atau respons gagal, tampilkan pesan retry; gerakan manual tidak diberi media buatan.
- SQLite versi5 menambahkan workout_progress secara aditif, tanpa menghapus jadwal/riwayat. Timer bukan device capability tambahan.
- Verifikasi revisi terbaru: flutter analyze tanpa issue,217pengujian lulus,buildAPKdebugberhasil. Build masih memberi warning dukungan toolchain Gradle/AGP/Kotlin mendatang. Notifikasi fisik/background dan detailAPIonline tetap perlu diuji pada HP.

## Revisi Detail Workout dan diagnosis pengingat

Sumber utama revisi: C:/Users/Acer/Documents/Semester 5/Multiplatform/aplikasi_gym. Folder UAS-Multiplatform-GET-FIT-GYM adalah salinan berbeda tanpa dependency notifikasi pada audit; jangan menggunakannya sebagai source build ini. Git publikasi berada di C:/Users/Acer/getfit-uas-publication/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform.

Detail Workout menggabungkan timer/checklist dan informasi sesi tanpa route workout tambahan. Detail gerakan dibuka pada bottom sheet. Timer menyimpan accumulated elapsed_seconds, run_started_at UTC, progress_status di SQLite versi6. Running terus dihitung di background/keluarhalaman; pause eksplisit menghentikan interval. Negative delta perubahanjam dijepit0; perubahanjam maju dapat meningkatkan durasi, bukan jammonotoniklintasreboot. Hanya simpanan yang berhasil diakui bertahan setelah crash. Migrasi4->6 membuat tabelprogress;5->6 menambah2kolom, tidak menghapus data.

Pengingat: detailbooleanlama bukanbuktiOSschedule. Kini inspectStatus memeriksa izin,channelblocked,pending/error/waktulewat. UjiNotifikasi memakai zonedSchedule30detik + pemeriksaanpending, bukan showlangsung. InexactAllowWhileIdle dapat terlambat dan tidak menjamin30detik tepat. Tidak meminta exactalarm. Rekonsiliasi tidak membatalkan alarmoverdueyangmasihpending. Ini memperbaiki jalurkegagalan kode, bukan buktipenyebabPushDay16.00diHP. Logperangkat belum tersedia; notifikasi fisik tetapBELUMterverifikasi.

Cara uji: Pengaturan -> Uji Notifikasi30detik -> izinkan -> pastikan pesantercatatpending -> Home/lockscreen -> tunggu (dapatditundaDoze). Bedakan swiperecents danForceStop. Untuk timer: MulaiWorkouts -> tunggu -> Home/tutupnormal -> bukaDetailWorkout -> waktu bertambah -> Jeda -> tunggu -> tidakbertambah -> lanjut -> selesaikandengan konfirmasi -> sejarahreadonly. Jangan uninstallaplikasidatapribadi; applicationId sama dengan projectgymlain.

Verifikasi revisiterakhir: flutterpubgetexit0,flutteranalyzeNoissuesfound,223tests passed,flutterbuildapkdebugberhasil. WarningtoolchainGradle/AGP/Kotlinmendatang tetapada. Pengujianotomatis bukan buktipenerimaannotifikasifisik. Tidak ada screenshot dibuat.
