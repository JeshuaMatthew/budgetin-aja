# Budgetin Aja

Aplikasi keuangan mahasiswa berbasis **Flutter** (`flutter_riverpod`, `go_router`, `fl_chart`, `shared_preferences`, **Firebase Auth & Cloud Firestore**, **Gemini AI**, dan **Vercel Blob**) untuk mencatat transaksi harian secara manual maupun AI (foto struk & suara), memantau batas pengeluaran harian (*forecast*), mengelola budget & target tabungan, menyinkronkan notifikasi transaksi Android, serta mengelola langganan Premium.

## Download Aplikasi (Android)

[![Download APK](https://img.shields.io/badge/Download-APK%20Android-2E7D32?style=for-the-badge&logo=android&logoColor=white)](https://github.com/JeshuaMatthew/budgetin-aja/releases/latest/download/app-release.apk)

- **Unduh langsung (versi terbaru):** [app-release.apk](https://github.com/JeshuaMatthew/budgetin-aja/releases/latest/download/app-release.apk)
- **Daftar semua rilis:** [GitHub Releases](https://github.com/JeshuaMatthew/budgetin-aja/releases)
- Saat memasang di Android, izinkan instalasi dari sumber tidak dikenal (*Install unknown apps*) jika diminta oleh sistem.

## Fitur Utama

- **Autentikasi & Onboarding 5 Langkah**: Masuk/daftar dengan email & kata sandi atau **Masuk/Daftar dengan Google** (Firebase Auth), dilanjutkan onboarding 5 langkah (intro fitur, status mahasiswa, pemasukan bulanan, sumber uang & target keuangan, serta rekening awal).
- **Dashboard & Forecast Harian**: Total saldo semua dompet dengan toggle sembunyikan saldo, batas pengeluaran harian, proyeksi saldo akhir bulan (*Aman / Perlu Perhatian / Berisiko*), grafik arus kas 30 hari (`fl_chart`), donat kategori interaktif, insight otomatis, pengingat harian & pemasukan (`flutter_local_notifications`), serta daftar transaksi terbaru.
- **Transaksi, Rincian Item & Multi-Akun**: Pencarian & filter berdasarkan tipe/dompet, pengelompokan per hari, rincian item belanja dalam transaksi, serta manajemen rekening Tunai, Rekening Bank, E-Wallet, dan Lainnya dengan peringatan saldo minus/habis.
- **Budget & Target Tabungan**: Rekomendasi alokasi budget otomatis dari pemasukan bulanan, progress pemakaian per kategori, batas pengeluaran harian, dan manajemen target tabungan (*goals*).
- **Analytics & Ekspor Laporan (CSV, JSON & PDF)**: Ringkasan pemasukan, pengeluaran, sisa bulan ini, *savings rate*, perbandingan dengan bulan lalu, tren 6 bulan vs 14 hari, breakdown kategori, serta ekspor laporan ke **CSV**, **JSON**, dan **PDF**.
- **Catat Cepat AI (Kamera Struk & Rekam Suara)**: Persetujuan privasi, kuota AI harian (5/hari Gratis, 50/hari Trial/Premium), pemindaian foto struk langsung lewat kamera/galeri & input suara Bahasa Indonesia via **Gemini AI** (`gemini-3.5-flash-lite`) dengan *fallback* parser lokal, diikuti layar verifikasi sebelum disimpan.
- **Sinkronisasi E-Wallet, Bank & Android Notification Listener**: Deteksi otomatis notifikasi transaksi Android (`NotificationListenerService` untuk e-wallet & m-banking) beserta antrean konfirmasi/simpan otomatis, serta impor mutasi rekening dari file/teks CSV.
- **Langganan Premium, Cloud Sync & Integrasi Admin Next.js**: Uji coba gratis 7 hari, paket **Bulanan (`Rp10.000 / 30 hari`)** dan **Semesteran (`Rp60.000 / 6 bulan`)**, pembayaran via **QRIS** atau **Transfer DANA**, unggah bukti bayar ke **Vercel Blob** (atau cadangan Firestore), sinkronisasi data *hybrid* ke **Cloud Firestore** untuk akun Trial/Premium, serta verifikasi pembayaran *real-time* melalui panel Admin Next.js terpisah (lihat [INTEGRASI_ADMIN_NEXTJS.md](INTEGRASI_ADMIN_NEXTJS.md)).

## Menjalankan Secara Lokal

Salin `.env.example` menjadi `.env` terlebih dahulu (file `.env` dibundel sebagai asset di `pubspec.yaml`), lalu isi konfigurasi Firebase, Gemini, dan Vercel Blob sesuai kebutuhan:

```bash
cp .env.example .env
flutter pub get
flutter run -d chrome --web-port 3000
```

Pengujian, analisis kode, dan build:

```bash
flutter analyze
flutter test
flutter build web
flutter build apk --release
```

## Rilis APK ke GitHub Releases

- **Rilis manual:** Build APK dengan `flutter build apk --release`, lalu buat rilis baru di halaman [Releases](https://github.com/JeshuaMatthew/budgetin-aja/releases/new) dan unggah `build/app/outputs/flutter-apk/app-release.apk`.
- **Rilis otomatis (GitHub Actions):** Tambahkan Repository Secret berikut di **Settings → Secrets and variables → Actions**, lalu push tag versi (misalnya `git tag v1.0.0 && git push origin v1.0.0`) atau jalankan workflow **Release Android APK** dari tab **Actions**:
  - `ENV_FILE`: isi konfigurasi `.env`.
  - `ANDROID_DEBUG_KEYSTORE_BASE64`: hasil encode Base64 dari `~/.android/debug.keystore` yang SHA-1-nya sudah terdaftar di Firebase Console agar Google Sign-In berfungsi pada APK hasil build CI.
