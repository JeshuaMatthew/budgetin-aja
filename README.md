# Budgetin Aja

Aplikasi manajemen keuangan mahasiswa berbasis **Flutter** (`flutter_riverpod`, `go_router`, `fl_chart`, `shared_preferences`).

## Fitur Utama

- **Autentikasi & Onboarding**: Daftar/masuk lokal dengan isolasi data per akun, akun demo cepat (`demo@kampus.ac.id` / `demo123`), serta wizard 4 langkah untuk menentukan aktivitas, pemasukan bulanan, sumber dana, target keuangan, dan dompet awal.
- **Pindai Struk & Catat Suara + Layar Verifikasi**: Input transaksi cepat via foto/teks struk maupun input suara natural Bahasa Indonesia, dilengkapi gerbang Persetujuan Privasi, manajemen Kuota AI harian, dan Layar Verifikasi sebelum disimpan.
- **Dashboard & Forecast Harian**: Ringkasan total saldo semua akun, batas pengeluaran harian adaptif, proyeksi akhir bulan, arus kas 30 hari, donat kategori, pemakaian budget, serta insight otomatis.
- **Transaksi & Multi-Akun**: Pencatatan pemasukan/pengeluaran per akun (Tunai, Rekening Bank, E-Wallet) dengan pencarian, filter tipe/akun, dan deteksi saldo habis atau minus.
- **Budget & Target Tabungan**: Alokasi budget bulanan beserta rekomendasi otomatis berdasarkan pemasukan, serta pelacakan target tabungan.
- **Analytics & Ekspor Laporan**: Ringkasan savings rate, perbandingan bulan lalu, tren pengeluaran 6 bulan, breakdown kategori, pola pengeluaran hari kuliah vs akhir pekan, dan ekspor laporan CSV/JSON.
- **Langganan Premium, Uji Coba 7 Hari & Panel Admin (Simulasi Lokal)**: Aktivasi Uji Coba Gratis 7 Hari (1x per akun), upload bukti pembayaran manual/QRIS, verifikasi antrean Admin dengan zoom bukti bayar, log audit, dan metrik konversi KPI.
- **Sinkronisasi E-Wallet & Bank**: Simulasi deteksi notifikasi otomatis (DANA, GoPay, BCA, QRIS) dan impor mutasi rekening CSV/teks.

## Menjalankan di Flutter Web

```bash
flutter pub get
flutter test
flutter run -d chrome
```
