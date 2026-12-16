# Panduan pengujian Android

Pengembang melaporkan notifikasi dan jadwal versi sebelumnya sudah bekerja di HP. Revisi terbaru tetap perlu diuji ulang. Isi hasil aktual setelah percobaan dilakukan, bukan berdasarkan hasil tes otomatis.

## Persiapan

Catat model HP, versi Android, tanggal, dan versi aplikasi. Gunakan perangkat uji atau cadangkan data penting. Application ID `com.example.aplikasi_gym` sama dengan beberapa proyek gym lain: instalasi bisa mengganti aplikasi tersebut. Jangan uninstall aplikasi berisi data penting. Backup source bukan backup database di HP.

Siapkan internet untuk katalog dan GIF. Jadwal, progres yang berhasil disimpan, riwayat, dan tema menggunakan penyimpanan lokal.

## Skenario

| Aspek | Langkah | Hasil yang diharapkan | Hasil aktual revisi ini |
| --- | --- | --- | --- |
| Pemulihan koneksi | Buka List Latihan offline, nyalakan internet, tekan Refresh | Daftar dimuat ulang tanpa keluar halaman | Belum diuji di HP |
| Filter aktif | Pilih kategori dan pencarian, lalu Refresh | Filter tetap aktif dan pagination kembali ke awal | Belum diuji di HP |
| Refresh gagal | Muat daftar, matikan internet, tekan Refresh | Data lama tetap tampil; pesan error dan Coba lagi tersedia | Belum diuji di HP |
| Request ganda | Tekan Refresh berulang saat loading | Tidak memicu request paralel | Belum diuji di HP |
| Pagination | Muat beberapa halaman lalu Refresh | Daftar dimulai kembali tanpa duplikasi | Belum diuji di HP |
| Jadwal | Buat jadwal multi-gerakan dengan target set/repetisi/beban | Target tersimpan dan terbaca setelah membuka ulang | Belum diuji di HP |
| Detail workout | Buka jadwal sebelum mulai | Seluruh gerakan terlihat dan timer belum berjalan | Belum diuji di HP |
| Detail gerakan | Ketuk gerakan saat workout; coba online dan offline | Rincian terbuka tanpa meninggalkan workout; kegagalan media diberi opsi retry | Belum diuji di HP |
| Timer tersimpan | Mulai, tunggu, tutup normal, lalu buka kembali | Durasi memasukkan interval berjalan sejak timestamp tersimpan | Belum diuji di HP |
| Jeda dan lanjut | Jeda, keluar halaman, tunggu, buka dan lanjutkan | Waktu berhenti selama jeda lalu berjalan kembali | Belum diuji di HP |
| Checklist | Tandai set, tunggu simpan, buka ulang aplikasi | Checklist yang berhasil disimpan tetap terbaca | Belum diuji di HP |
| Sesi tertunda | Buka jadwal dengan workout belum selesai | Ada pilihan lanjut atau mulai baru dengan konfirmasi | Belum diuji di HP |
| Batal mulai baru | Batalkan konfirmasi penggantian sesi | Progres lama tidak berubah | Belum diuji di HP |
| Penyelesaian | Selesaikan workout dan konfirmasi | Riwayat menyimpan waktu, durasi dan checklist; jadwal tetap ada | Belum diuji di HP |
| Jadwal berulang | Kerjakan jadwal yang sama dua kali | ID hasil sesi berbeda; riwayat pertama tidak tertimpa | Belum diuji di HP |
| Riwayat | Buka hasil selesai | Hasil baca saja dan terpisah dari rencana | Belum diuji di HP |
| Pengingat | Buat jadwal mendatang dan aktifkan pengingat | Jadwal tersimpan; status pendaftaran Android dijelaskan | Belum diuji di HP |
| Notifikasi fisik | Kembali ke Home HP atau kunci layar, tunggu alarm | Notifikasi muncul sesuai kebijakan Android | Belum diuji di HP |
| Ketuk notifikasi | Ketuk alarm jadwal | Workout terkait terbuka; ID terhapus ditangani aman | Belum diuji di HP |
| Edit pengingat | Ubah jam sebelum alarm lama muncul | Alarm diperbarui tanpa ID ganda | Belum diuji di HP |
| Pembatalan alarm | Nonaktifkan/hapus jadwal; selesaikan workout pada jadwal uji lain | Alarm tak diperlukan dibatalkan tanpa menghilangkan hasil | Belum diuji di HP |
| Izin ditolak | Tolak izin lalu simpan jadwal | Ada penjelasan; jadwal tetap tersimpan | Belum diuji di HP |
| Tes notifikasi | Jalankan tes di Pengaturan lalu tunggu di background | Status pending dan pengiriman fisik diperiksa terpisah | Belum diuji di HP |
| SQLite offline | Matikan internet, edit jadwal dan buka ulang aplikasi | Data lokal terbaca setelah simpan berhasil | Belum diuji di HP |
| SharedPreferences | Ganti tema lalu buka ulang aplikasi | Tema pilihan tetap aktif | Belum diuji di HP |
| Responsif | Coba kedua tema, layar kecil, font besar dan keyboard | Isi dapat digulir; tombol tidak tertutup dan tidak overflow | Belum diuji di HP |
| Reboot | Restart HP dengan pengingat mendatang | Data tetap ada; periksa pemulihan alarm boot receiver | Belum diuji di HP |

## Batasan dan bukti

Timer menggunakan timestamp. Perubahan jam perangkat dapat memengaruhi durasi. Hanya penyimpanan yang sudah berhasil sebelum proses dihentikan yang dapat dipulihkan; crash tidak menjamin perubahan terakhir tersimpan.

Bedakan swipe recent apps dengan Force Stop di Settings. Force Stop dapat memblokir alarm sampai aplikasi dibuka kembali. Doze dan penghemat baterai dapat menunda `inexactAllowWhileIdle`; tes 30 detik bukan janji pengiriman tepat waktu.

Catat hasil aktual, kendala, dan screenshot asli. Beri nomor serta keterangan untuk gambar laporan PDF. Tes dengan fake API/database atau adapter notifikasi bukan bukti koneksi ExerciseDB, penyimpanan sandbox, atau penerimaan notifikasi fisik di HP.
