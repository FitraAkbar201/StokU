# Changelog

## Gate 1 — Fondasi Aplikasi StokU

### Jadi
- Menambahkan struktur folder `models`, `providers`, dan `screens`.
- Membuat model data barang dan pengelolaan data menggunakan Provider.
- Mengimplementasikan halaman Dashboard, Daftar Barang, Tambah Barang, Detail Barang, dan Edit Barang.
- Mengimplementasikan alur pengelolaan data barang menggunakan data sementara.
- Menambahkan pencarian dan validasi input barang.

### Macet
- Mengalami stuck pada saat run aplikasi menggunakan device emulator android dan saat mengakses pengaturan ukuran teks.
- Mengalami kesalahan referensi kelas pada aplikasi dan masalah *overflow* di dashboard ketika skala teks diperbesar menjadi 150%.

### Keputusan
- Melakukan *cold boot* pada emulator android yang digunakan.
- Menambahkan code sementara pada `lib/main.dart` agar skala teks menjadi 150% yang digunakan sebagai validasi pengujian tampilan.
- Menghapus kembali kode simulasi skala teks setelah pengujian selesai agar aplikasi menggunakan skala teks normal.

### AI
- Menggunakan ChatGPT untuk membantu penyusunan struktur kode, penjelasan error beserta solusinya, dan panduan pengujian aplikasi.
- Prompt utama yang digunakan:

  > Bantu saya untuk menyelesaikan pembuatan tahap G1. Untuk ketentuannya sudah saya cantumkan di dalam file. Sebelum lanjut ke tahap pengerjaan, berikan saya penjelasan mengenai apa saja yang harus diselesaikan di tahap ini, kemudian beri saya panduan lengkap mengenai alur pengerjaannya.

- Melakukan penyesuaian kode secara manual berdasarkan hasil pengujian dan arahan yang diberikan, termasuk perubahan `childAspectRatio` pada `lib/screens/dashboard_screen.dart` serta beberapa bagian kode lainnya.

### Video Demo G1
- Link video: https://youtu.be/UgO-c-pmF00

---

## Gate 2 — Data

### Jadi
- Mengintegrasikan Supabase melalui HTTP REST API untuk operasi tambah, baca, ubah, dan hapus data barang.
- Mengimplementasikan autentikasi registrasi dan login menggunakan email dan password, dengan penyimpanan token secara aman menggunakan Flutter Secure Storage.
- Menambahkan SQLite sebagai penyimpanan lokal agar data tetap tersedia setelah aplikasi ditutup.
- Mengimplementasikan pendekatan *offline-first*, sehingga pengguna tetap dapat membaca dan mengubah data barang tanpa koneksi internet.
- Menambahkan sinkronisasi otomatis perubahan data lokal ke Supabase ketika koneksi internet kembali tersedia.
- Mengimplementasikan klasifikasi penanganan kesalahan untuk membedakan gangguan jaringan, autentikasi, otorisasi, validasi, server, dan konfigurasi.
- Menambahkan pengujian otomatis untuk tampilan Dashboard dan penanganan sesi autentikasi tidak valid.

### Macet
- Pada pengujian awal, perubahan data belum langsung terlihat di Supabase ketika koneksi internet terputus atau proses sinkronisasi belum berjalan kembali. Hal ini diduga karena sinkronisasi masih bergantung pada pemanggilan ulang proses pemuatan data.
- Mengatasi kendala tersebut dengan menambahkan pemantauan perubahan konektivitas dan pemicu sinkronisasi otomatis menggunakan `connectivity_plus`.

### Keputusan
- Menggunakan pendekatan *offline-first* dengan SQLite sebagai penyimpanan lokal dan Supabase REST API sebagai server.
- Memilih pendekatan ini agar pengguna tetap dapat mengelola data barang ketika tidak memiliki koneksi internet. Perubahan disimpan terlebih dahulu di perangkat, kemudian dikirim ke server ketika koneksi kembali tersedia.

### AI
- Menggunakan ChatGPT untuk membantu penanganan kesalahan, perbaikan kode, serta penyusunan dan analisis pengujian.
- Prompt utama yang digunakan:

  > [Bantu saya untuk analisa proses pengerjaan tahap G2 dengan ketentuan seperti berikut, berikan saya penjelasan detail dan panduan lengkap yang terstruktur untuk proses pengerjaan pada tahap ini secara bertahap.]

- Melakukan pemeriksaan dan penyesuaian kode secara manual berdasarkan hasil pengujian, termasuk memperbaiki implementasi autentikasi, sinkronisasi data, validasi input, dan penanganan kesalahan.

### Video Demo G2
- Link video: https://youtu.be/DM-5OKVuyqw