# Pengujian perangkat — belum dieksekusi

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
