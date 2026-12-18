# GET FIT GYM — UAS Pemrograman Multiplatform

Faril Isra Albiansyah · 240605110087 · Kelas A
Teknik Informatika, UIN Maulana Malik Ibrahim Malang

GET FIT GYM adalah aplikasi Flutter untuk mencari gerakan latihan, menyusun jadwal, menjalankan workout, dan menyimpan hasil latihan di perangkat. Proyek ini melanjutkan aplikasi UTS. Penambahan device capability pada UAS adalah notifikasi lokal Android untuk pengingat jadwal.

## Fitur

- Katalog ExerciseDB OSS dengan pencarian, filter, pagination, GIF dan instruksi jika tersedia.
- Tombol Refresh pada List Latihan untuk meminta ulang data tanpa keluar halaman. Filter tetap digunakan dan kegagalan refresh tidak menghapus daftar lama.
- Jadwal multi-gerakan dengan target set, repetisi, beban, catatan, dan pengingat opsional.
- Detail dan aktivitas workout dalam satu halaman: timer, jeda/lanjut, checklist set, progres, dan detail gerakan melalui bottom sheet.
- Jadwal dapat digunakan kembali. Setiap sesi aktual memiliki hasil tersendiri di riwayat, bukan menggantikan rencana latihan.
- SQLite menyimpan data latihan; SharedPreferences menyimpan pilihan Light/Dark Mode.

Katalog dan media baru membutuhkan internet. Penyimpanan jadwal, progres dan riwayat tidak menggunakan Firebase. Proyek ini tidak menambah kamera, galeri, GPS, atau device capability lain.

## Ketahanan katalog saat ExerciseDB dibatasi

HTTP 429 (termasuk respons Cloudflare `error code: 1027`) berasal dari pembatasan/kuota upstream, bukan kerusakan jadwal. Aplikasi menampilkan penjelasan, menyimpan jeda permintaan, dan menghormati `Retry-After` (detik atau tanggal HTTP). Jika header tidak valid/tidak tersedia, jeda lokal satu menit digunakan; ini **bukan janji layanan pulih dalam satu menit**. Tidak ada retry otomatis. Tombol retry aktif kembali setelah jeda untuk dicoba secara manual.

SharedPreferences yang sudah tersedia menyimpan maksimal 20 halaman respons katalog sukses (maksimal 250.000 karakter per respons). Kunci menggunakan URL permintaan lengkap, termasuk limit, pencarian, filter dan cursor. Saat jaringan/server gagal, hanya cache permintaan yang sama dipakai dan diberi label **Cache / offline**, waktu simpan, serta peringatan data mungkin usang. GIF tidak disimpan untuk offline. Cache opsional; kegagalan penyimpanan tidak menggagalkan hasil online.

Cache baru tersedia **setelah permintaan pernah berhasil**. Instalasi baru/cache kosong tetap menampilkan error; aplikasi tidak membuat data katalog palsu. Cache lama tidak menjamin seluruh katalog tersedia. Jadwal dan riwayat SQLite tidak diubah. Kegagalan refresh mempertahankan data hanya untuk permintaan yang sama; pergantian pencarian/filter tidak memakai daftar permintaan lain. Pengujian memakai respons HTTP tiruan, bukan bukti upstream sudah pulih atau uji restart fisik Android.

## Teknologi

Flutter dan Dart, GetX, `http`, `sqflite`, `path`, `shared_preferences`, `flutter_local_notifications` 18.0.1, serta `timezone` 0.9.4. Versi lengkap tercatat di `pubspec.yaml` dan `pubspec.lock`.

## Menjalankan aplikasi

Siapkan Flutter SDK yang mendukung batas SDK dalam pubspec, Android SDK/JDK, dan perangkat atau emulator Android.

```bash
git clone https://github.com/Farilzzz/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform.git
cd 240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform
flutter pub get
flutter run
```

Windows dapat memerlukan Developer Mode untuk symlink plugin. Dependency yang berhasil diunduh belum berarti penyiapan plugin semua platform berhasil.

Application ID `com.example.aplikasi_gym` sama dengan beberapa proyek gym lain. Jangan memasang APK di atas aplikasi berisi data penting tanpa backup. Uninstall dapat menghapus database lokal.

## Alur workout

Buka Jadwal, pilih rencana, periksa gerakan, lalu tekan Mulai Workout. Gunakan Jeda atau Lanjutkan sesuai kebutuhan. Detail gerakan tidak menutup halaman workout. Sesi yang belum selesai dapat dilanjutkan; pembuatan sesi pengganti memerlukan konfirmasi.

Setelah workout selesai, hasil masuk Riwayat dan jadwal tetap tersedia untuk latihan berikutnya. Timer memulihkan interval berjalan dari timestamp yang tersimpan. Waktu saat jeda tidak dihitung. Perubahan jam perangkat dapat memengaruhi durasi; hanya perubahan yang sudah berhasil disimpan yang dapat dipulihkan setelah proses berhenti.

## Notifikasi

Pengingat bersifat opsional. Penolakan izin tidak menghalangi penyimpanan jadwal. Pengaturan menyediakan tes notifikasi dan status yang membantu membedakan konfigurasi pengingat dari alarm yang terdaftar di Android.

Alarm menggunakan `inexactAllowWhileIdle`, tanpa izin exact alarm. Doze dan penghemat baterai dapat menunda pengiriman. Force Stop dapat memblokir alarm sampai aplikasi dibuka kembali. Pendaftaran alarm yang berhasil bukan bukti notifikasi fisik sudah diterima.

## Pengujian dan laporan

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Verifikasi akhir: `flutter pub get` berhasil, `flutter analyze` tidak menemukan issue, 247 tes lulus, dan APK debug berhasil dibangun. Rincian serta batas pengujian dicatat pada `docs/UAS_TECHNICAL_REPORT.md`. Panduan pengujian HP tersedia di `docs/UAS_MANUAL_TEST.md`. Pengembang melaporkan notifikasi dan jadwal versi sebelumnya sudah bekerja di Android; revisi terbaru belum dinyatakan lulus pengujian HP.

Laporan teknis mengikuti bab dan subbab ketentuan dosen. Untuk pengumpulan akhir, lengkapi screenshot asli bernomor, hasil pengujian perangkat, cover beserta logo fakultas, lalu ekspor menjadi PDF. PDF harus diunggah ke Google Drive dengan akses Viewer untuk siapa saja yang memiliki link. Berkas Markdown ini bukan pengganti PDF tersebut.

Referensi proyek UTS: https://github.com/Farilzzz/UTS-Pemrograman-Multiplatform-GET-FIT-GYM

Folder kerja revisi ini: `C:/Users/Acer/getfit-uas-publication/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform`. APK dihasilkan dari folder ini, bukan dari salinan proyek lain. Build/cache, database runtime, dan konfigurasi pribadi tidak disertakan dalam source repository.
