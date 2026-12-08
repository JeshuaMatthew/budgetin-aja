# Budgetin Aja

Aplikasi keuangan mahasiswa berbasis **Flutter** (`flutter_riverpod`, `go_router`, `fl_chart`, `shared_preferences`) untuk mencatat transaksi harian, memantau batas pengeluaran harian (*forecast*), mengelola budget & target tabungan, serta mensimulasikan pencatatan cepat AI dan sinkronisasi e-wallet/bank secara lokal di perangkat.

## Download Aplikasi (Android)

[![Download APK](https://img.shields.io/badge/Download-APK%20Android-2E7D32?style=for-the-badge&logo=android&logoColor=white)](https://github.com/JeshuaMatthew/budgetin-aja/releases/latest/download/app-release.apk)

- **Unduh langsung (versi terbaru):** [app-release.apk](https://github.com/JeshuaMatthew/budgetin-aja/releases/latest/download/app-release.apk)
- **Daftar semua rilis:** [GitHub Releases](https://github.com/JeshuaMatthew/budgetin-aja/releases)
- Saat memasang di Android, izinkan instalasi dari sumber tidak dikenal (*Install unknown apps*) jika diminta oleh sistem.

## Fitur Utama

- **Autentikasi & Onboarding 4 Langkah**: Masuk/daftar akun lokal (tersedia tombol *Coba Akun Demo* `demo@kampus.ac.id` / `demo123`), setup status mahasiswa, pemasukan bulanan, sumber uang, target keuangan, dan rekening awal.
- **Dashboard & Forecast Harian**: Total saldo semua dompet dengan toggle sembunyikan saldo, batas pengeluaran harian, proyeksi saldo akhir bulan (*Aman / Perlu Perhatian / Berisiko*), grafik arus kas 30 hari (`fl_chart`), donat kategori interaktif, insight otomatis, dan daftar transaksi terbaru.
- **Transaksi & Multi-Akun**: Pencarian & filter berdasarkan tipe/dompet, dikelompokkan per hari, serta manajemen akun Tunai, Rekening Bank, dan E-Wallet dengan peringatan saldo minus/habis.
- **Budget & Target Tabungan**: Rekomendasi alokasi budget otomatis dari pemasukan bulanan, progress pemakaian per kategori, batas pengeluaran harian, dan manajemen target tabungan (*goals*).
- **Analytics & Ekspor Laporan**: Ringkasan pemasukan, pengeluaran, sisa bulan ini, *savings rate*, perbandingan dengan bulan lalu, tren 6 bulan, breakdown kategori, serta ekspor laporan ke CSV & JSON.
- **Catat Cepat AI (Pindai Struk & Catat Suara)**: Persetujuan privasi, batas kuota AI harian (5/hari Gratis, 50/hari Trial/Premium), parser teks struk belanja & input suara Bahasa Indonesia, diikuti layar verifikasi sebelum disimpan.
- **Sinkronisasi E-Wallet & Bank**: Simulator deteksi notifikasi GoPay/DANA/BCA/QRIS dengan antrean konfirmasi dan opsi simpan otomatis, serta impor mutasi rekening CSV/teks.
- **Langganan & Panel Verifikasi Admin Lokal**: Aktivasi uji coba gratis 7 hari, unggah bukti pembayaran manual, serta panel admin lokal untuk menyetujui/menolak pengajuan, melihat KPI konversi, dan memeriksa log audit.

## Menjalankan Secara Lokal

```bash
flutter pub get
flutter run -d chrome --web-port 3000
```

Pengujian & analisis kode:

```bash
flutter analyze
flutter test
flutter build web
```

## Rilis APK ke GitHub Releases

- **Rilis manual:** Build APK dengan `flutter build apk --release`, lalu buat rilis baru di halaman [Releases](https://github.com/JeshuaMatthew/budgetin-aja/releases/new) dan unggah `build/app/outputs/flutter-apk/app-release.apk`.
- **Rilis otomatis (GitHub Actions):** Tambahkan Repository Secret `ENV_FILE` berisi konfigurasi `.env` di **Settings → Secrets and variables → Actions**, lalu push tag versi (misalnya `git tag v1.0.0 && git push origin v1.0.0`) atau jalankan workflow **Release Android APK** dari tab **Actions**.
