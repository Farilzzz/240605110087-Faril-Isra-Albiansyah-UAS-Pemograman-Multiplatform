# Pengujian perangkat — belum dieksekusi

## Revisi Detail Workout dan diagnosis pengingat
Sumber utama revisi: C:/Users/Acer/Documents/Semester 5/Multiplatform/aplikasi_gym. Folder UAS-Multiplatform-GET-FIT-GYM adalah salinan berbeda tanpa dependency notifikasi pada audit; jangan menggunakannya sebagai source build ini. Git publikasi berada di C:/Users/Acer/getfit-uas-publication/240605110087-Faril-Isra-Albiansyah-UAS-Pemograman-Multiplatform.

Detail Workout menggabungkan timer/checklist dan informasi sesi tanpa route workout tambahan. Detail gerakan dibuka pada bottom sheet. Timer menyimpan accumulated elapsed_seconds, run_started_at UTC, progress_status di SQLite versi6. Running terus dihitung di background/keluarhalaman; pause eksplisit menghentikan interval. Negative delta perubahanjam dijepit0; perubahanjam maju dapat meningkatkan durasi, bukan jammonotoniklintasreboot. Hanya simpanan yang berhasil diakui bertahan setelah crash. Migrasi4->6 membuat tabelprogress;5->6 menambah2kolom, tidak menghapus data.

Pengingat: detailbooleanlama bukanbuktiOSschedule. Kini inspectStatus memeriksa izin,channelblocked,pending/error/waktulewat. UjiNotifikasi memakai zonedSchedule30detik + pemeriksaanpending, bukan showlangsung. InexactAllowWhileIdle dapat terlambat dan tidak menjamin30detik tepat. Tidak meminta exactalarm. Rekonsiliasi tidak membatalkan alarmoverdueyangmasihpending. Ini memperbaiki jalurkegagalan kode, bukan buktipenyebabPushDay16.00diHP. Logperangkat belum tersedia; notifikasi fisik tetapBELUMterverifikasi.

Cara uji: Pengaturan -> Uji Notifikasi30detik -> izinkan -> pastikan pesantercatatpending -> Home/lockscreen -> tunggu (dapatditundaDoze). Bedakan swiperecents danForceStop. Untuk timer: MulaiWorkouts -> tunggu -> Home/tutupnormal -> bukaDetailWorkout -> waktu bertambah -> Jeda -> tunggu -> tidakbertambah -> lanjut -> selesaikandengan konfirmasi -> sejarahreadonly. Jangan uninstallaplikasidatapribadi; applicationId sama dengan projectgymlain.

Verifikasi revisiterakhir: flutterpubgetexit0,flutteranalyzeNoissuesfound,223tests passed,flutterbuildapkdebugberhasil. WarningtoolchainGradle/AGP/Kotlinmendatang tetapada. Pengujianotomatis bukan buktipenerimaannotifikasifisik. Tidak ada screenshot dibuat.


Gunakan perangkat pengujian atau backup data dahulu. Application ID com.example.aplikasi_gym sama dengan beberapa project gym lain: instalasi dapat mengganti aplikasi dengan ID yang sama dan memengaruhi data. Jangan uninstall aplikasi berisi data penting. Backup source bukan backup database sandbox HP.

1. Jalankan flutter run pada Android, buka Jadwal & Riwayat -> Buat Jadwal. Tambah gerakan manual tanpa internet dan pastikan set/repetisi/berat/catatan tersimpan.
2. Pilih tanggal mendatang dan aktifkan pengingat. Pilih jam beberapa menit mendatang, izinkan notifikasi Android, simpan. Pastikan nama/tanggal/jam sesuai jadwal sebenarnya.
3. Pindah halaman lalu tekan Home perangkat. Tunggu notifikasi sistem. Penjadwalan inexactAllowWhileIdle dapat terlambat karena Doze/penghemat baterai; bukan alarm presisi.
4. Ketuk notifikasi. Pastikan detail jadwal terkait terbuka; jika jadwal dihapus tampilkan pesan aman.
5. Edit waktu sebelum alarm lama muncul. Pastikan hanya satu pengingat dengan ID jadwal yang sama; tidak muncul dua notifikasi untuk perubahan yang sama.
6. Nonaktifkan pengingat, lalu uji hapus jadwal dan tandai selesai pada jadwal lain. Pastikan alarm terkait dibatalkan, riwayat tidak hilang.
7. Tolak izin notifikasi pada instalasi/perangkat uji. Pastikan ada penjelasan dan jadwal tetap tersimpan. Aktifkan lewat Settings Android, buka ulang lalu simpan ulang pengingat.
8. Uji swipe aplikasi dari recent apps dan tunggu alarm. Bedakan dari Force Stop di Settings: Android dapat menghentikan alarm/receiver aplikasi force-stopped sampai dibuka manual; ini batas sistem, bukan jaminan pengingat tetap hidup.
9. Restart aplikasi dan reboot perangkat uji. Pastikan SQLite dan tema tetap terbaca; receiver boot mencoba memulihkan alarm. Uji tanggal/jam/timezone setelah perubahan zona waktu; buka aplikasi untuk rekonsiliasi.
10. Matikan internet: CRUD jadwal/riwayat dan preferensi tema tetap digunakan. Katalog/GIF baru bergantung jaringan, tampilkan error dan Coba Lagi. Pulihkan jaringan lalu retry.
11. Uji Light/Dark, layar kecil, font besar, keyboard terbuka, tombol batal/simpan dan error database.

Catat tanggal, perangkat, versi Android, langkah, hasil nyata, dan screenshot asli. Jangan mengisi tabel hasil lulus sebelum dicoba. UI/widget tests dan APK build tidak membuktikan notifikasi fisik muncul.
