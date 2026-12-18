# Stockisi

anggota kelompok :
1. M Iqbal Burhanuddin - 5026241085 - chesstodaria
2. Izaaz Verdiansyah Khaisan Athif - 5026241194 - izaaz-v
3. Adhima Anfasa Bilqi - 5026241267 - FasaBil
4. Ghanendra Dzakwan Wiradikusumah - 5026241127 - Dzak07
5. Waffi Haris Ashari - 5026241020 - WaffiHaris
6. Aurelyo Nouvabryano Akhmad - 5026241175 - relldw
7. Faiz Furqon Explorer - 5026241117 - Faizexplocode


Aplikasi Flutter untuk operator gudang manufaktur: Receiving, Intransit, Kartu
Stok, Label QR, dan Riwayat transaksi. Proyek kelompok mata kuliah Teknologi
Berkas, Kelas B.

Dokumen proyek ada di folder [`docs/`](docs/), aturan kerja untuk agen AI ada di
[`AGENTS.md`](AGENTS.md), pembagian berkas per anggota ada di
[`docs/PEMBAGIAN.md`](docs/PEMBAGIAN.md), dan serah terima layer data ada di
[`docs/HANDOFF.md`](docs/HANDOFF.md).

## Menjalankan

Butuh Flutter stable dengan Dart **3.12.2 atau lebih baru**. Diuji di Flutter
3.44.5 (Dart 3.12.2) dan 3.47.9 (Dart 3.13.7).

```bash
flutter pub get
flutter run -d chrome
```

Bawaan memakai **Supabase** (`lib/config/supabase_config.dart`), jadi butuh
internet. Untuk demo tanpa internet, kembali ke repository tiruan di memori:

```bash
flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=false
```

Target lain: `flutter run -d windows`, atau emulator Android
(`flutter emulators --launch Medium_Tablet`). Scan QR butuh kamera; di browser
`mobile_scanner` memuat pustaka ZXing dari CDN, jadi scan di web juga butuh
internet.

## Memeriksa

```bash
flutter analyze     # harus "No issues found!"
flutter test        # 143 test
```

Uji otomatis memakai repository tiruan. Perubahan pada RPC, RLS, atau Edge
Function diuji manual dengan langkah di `docs/DEMO.md`.

## Akun demo

Kata sandi semua akun: `stockisi123`.

| NIK | Nama | Gudang | Status |
| :--- | :--- | :--- | :--- |
| `210457` | Budi Santoso | WH01 Gudang Bahan Baku Sidoarjo | aktif |
| `210512` | Rina Wulandari | WH01 | aktif |
| `220118` | Siti Rahmawati | WH02 Gudang Barang Jadi Pasuruan | aktif |
| `198803` | Agus Prasetyo | WH01 | nonaktif |

## Backend

Project Supabase: `btbwmdzffjquhfgvuesb` (region Singapore).

```text
supabase/
├── migrations/            skema, RLS, RPC, seed (0001-0013)
└── functions/login/       NIK + kata sandi -> sesi Supabase Auth
```

Anon key di `lib/config/supabase_config.dart` memang publik; yang membatasi
akses adalah RLS. **Service role key tidak boleh masuk repo.** Cara menerapkan
migrasi, mendeploy Edge Function, dan pemetaan tabel ada di
[`docs/HANDOFF.md`](docs/HANDOFF.md).

## Struktur

```text
lib/
├── main.dart              titik komposisi, satu-satunya tempat memilih
│                          sumber data (Supabase atau tiruan)
├── app.dart               MaterialApp + MultiProvider + locale id
├── config/                konfigurasi Supabase
├── models/                bentuk data, mengikuti tabel laporan bagian 2.7
├── data/
│   ├── transaction_rules.dart   aturan bisnis CONTEXT bagian 6 sebagai
│   │                            fungsi murni
│   ├── repositories/            kontrak repository
│   ├── mock/                    backend tiruan di memori + data dummy
│   └── supabase/                implementasi Supabase (termasuk draf)
├── screens/               layar, mengikuti Tabel 2.1 laporan
├── viewmodels/            state per layar (provider)
├── services/              format, sesi, peluncur scanner, payload QR
├── theme/                 satu-satunya sumber warna, jarak, dan gaya teks
└── widgets/               komponen yang dipakai lebih dari satu layar
```

Layar tidak tahu dari mana datanya berasal. `main.dart` yang memilih, lewat
flag `STOCKISI_USE_SUPABASE`.

## Package

| Package | Dipakai untuk |
| :--- | :--- |
| `provider` | state management, sama dengan aplikasi lama |
| `flutter_localizations` | locale `id` |
| `flutter_secure_storage` | sesi login di perangkat |
| `mobile_scanner` | memindai QR barang |
| `barcode` | menggambar QR di layar Label QR |
| `intl` | format tanggal dan angka |
| `supabase_flutter` | Auth, PostgREST, dan pemanggilan RPC |

Batas versi `intl` dan `sdk` di `pubspec.yaml` sengaja lebih longgar dari yang
dipakai saat pengembangan, supaya proyek bisa dibuka di Flutter 3.44.5 maupun
3.47.9.
