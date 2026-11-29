# Stockisi

Aplikasi Flutter untuk operator gudang manufaktur: Receiving, Intransit, Kartu
Stok, Label QR, dan Riwayat transaksi. Proyek kelompok mata kuliah Teknologi
Berkas, Kelas B.

Dokumen proyek ada di folder [`docs/`](docs/), aturan kerja untuk agen AI ada di
[`AGENTS.md`](AGENTS.md), dan pembagian berkas per anggota ada di
[`docs/PEMBAGIAN.md`](docs/PEMBAGIAN.md).

## Menjalankan

Butuh Flutter stable dengan Dart **3.12.2 atau lebih baru**. Diuji di Flutter
3.44.5 (Dart 3.12.2) dan 3.47.9 (Dart 3.13.7).

```bash
flutter pub get
flutter run -d chrome
```

Bawaan memakai repository tiruan di memori (`lib/data/mock/`), jadi tidak butuh
internet. Untuk memakai Supabase:

```bash
flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=true
```

Target lain: `flutter run -d windows`, atau emulator Android
(`flutter emulators --launch Medium_Tablet`).

## Memeriksa

```bash
flutter analyze     # harus "No issues found!"
flutter test        # 135 test
```

## Akun demo

Kata sandi semua akun: `stockisi123`.

| NIK | Nama | Gudang | Status |
| :--- | :--- | :--- | :--- |
| `210457` | Budi Santoso | WH01 Gudang Bahan Baku Sidoarjo | aktif |
| `210512` | Rina Wulandari | WH01 | aktif |
| `220118` | Siti Rahmawati | WH02 Gudang Barang Jadi Pasuruan | aktif |
| `198803` | Agus Prasetyo | WH01 | nonaktif |

## Struktur

```text
lib/
├── main.dart              titik komposisi, satu-satunya tempat memilih
│                          sumber data (tiruan atau Supabase)
├── app.dart               MaterialApp + MultiProvider + locale id
├── config/                konfigurasi Supabase
├── models/                bentuk data, mengikuti tabel laporan bagian 2.7
├── data/
│   ├── transaction_rules.dart   aturan bisnis CONTEXT bagian 6 sebagai
│   │                            fungsi murni
│   ├── repositories/            kontrak repository
│   ├── mock/                    backend tiruan di memori + data dummy
│   ├── supabase/                implementasi Supabase
│   └── local/                   draf lokal per operator
├── screens/               layar, mengikuti Tabel 2.1 laporan
├── viewmodels/            state per layar (provider)
├── services/              format, sesi, peluncur scanner, payload QR
├── theme/                 satu-satunya sumber warna, jarak, dan gaya teks
└── widgets/               komponen yang dipakai lebih dari satu layar
```

Layar tidak tahu dari mana datanya berasal. `main.dart` yang memilih, lewat
flag `STOCKISI_USE_SUPABASE`.

`supabase/` berisi migrasi SQL (skema, RLS, RPC `submit_transaction`) dan Edge
Function `login` yang menerjemahkan NIK menjadi sesi Supabase Auth.

## Package

| Package | Dipakai untuk |
| :--- | :--- |
| `provider` | state management, sama dengan aplikasi lama |
| `flutter_localizations` | locale `id` |
| `flutter_secure_storage` | menyimpan sesi di perangkat |
| `mobile_scanner` | memindai QR barang |
| `barcode` | menggambar QR di layar Label QR |
| `intl` | format tanggal dan angka |
| `supabase_flutter` | Auth, PostgREST, dan pemanggilan RPC |

Batas versi `intl` dan `sdk` di `pubspec.yaml` sengaja lebih longgar dari yang
dipakai saat pengembangan, supaya proyek bisa dibuka di Flutter 3.44.5 maupun
3.47.9.
