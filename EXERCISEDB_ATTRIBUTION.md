# ExerciseDB OSS — Atribusi dan Dokumentasi Penggunaan

Aplikasi Gym ini mengintegrasikan repositori latihan terbuka dari **ExerciseDB OSS** yang disediakan oleh **AscendAPI**.

## 1. Spesifikasi dan Endpoint API
- **Dokumentasi Resmi**: https://oss.exercisedb.dev/docs
- **Base Endpoint**: `https://oss.exercisedb.dev/api/v1`
- **Resource Path**: `GET /exercises`
- **Query Parameters**:
  - `limit`: Jumlah data per halaman (dibatasi server maksimal 25 item, default 20/25).
  - `after`: ID kursor forward pagination untuk memuat halaman berikutnya (`meta.nextCursor`).
  - `bodyParts`: Filter server-side berdasarkan bagian tubuh (misalnya `chest`, `back`, `shoulders`).
  - `targetMuscles`: Filter server-side berdasarkan otot spesifik (misalnya `biceps`, `pectorals`, `erector spinae`).
  - `name`: Pencarian teks berdasarkan nama latihan (misalnya `curl`, `press`).

## 2. Struktur Envelope dan Atribut Data
- **Envelope Respons**:
  ```json
  {
    "success": true,
    "meta": {
      "total": 1500,
      "hasNextPage": true,
      "hasPreviousPage": false,
      "nextCursor": "0CXGHya"
    },
    "data": [
      {
        "exerciseId": "01qpYSe",
        "name": "upward facing dog",
        "gifUrl": "https://static.exercisedb.dev/media/01qpYSe.gif",
        "bodyParts": ["back"],
        "equipments": ["bodyweight"],
        "targetMuscles": ["erector spinae"],
        "secondaryMuscles": ["deltoids", "pectorals"],
        "instructions": ["Step:1 ..."]
      }
    ]
  }
  ```

## 3. Penanganan Media dan Animasi
- Media demonstrasi animasi latihan bersumber langsung dari field `gifUrl` aktual pada record data ExerciseDB OSS (`image/gif`), bukan dari aset acak atau URL fiktif.
- Widget `ExerciseGifPreview` menerapkan:
  - Lazy loading dan aspect ratio yang proporsional (`BoxFit.contain`).
  - `gaplessPlayback: false` untuk mencegah gambar latihan sebelumnya tertahan saat berpindah item.
  - Indikator progres dengan persentase byte ketika `expectedTotalBytes` tersedia, serta indikator putar indeterminat jika tidak diketahui.
  - Fallback aman (`errorBuilder`) menggunakan placeholder netral bertema konsisten ketika media tidak dapat dimuat atau koneksi terputus.

## 4. Hak Cipta dan Penggunaan Edukatif
- Penggunaan API ini dalam proyek `aplikasi_gym` sepenuhnya untuk tujuan akademik/tugas kuliah pemrograman multiplatform (UTS/UAS).
- Seluruh hak cipta data dan konten animasi tetap menjadi milik AscendAPI dan kontributor ExerciseDB OSS.
- Penggunaan komersial atau redistribusi massal di luar lingkup akademik tunduk pada ketentuan lisensi resmi yang berlaku dari AscendAPI.
