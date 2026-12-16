# Skrip Demo Presentasi

Ada dua mode menjalankan aplikasi:

| Mode | Perintah | Data | Cocok untuk |
| :--- | :--- | :--- | :--- |
| Supabase (bawaan) | `flutter run -d chrome` | Tersimpan di server, bertahan setelah refresh dan antar perangkat | Demo backend, bukti CRUD benar-benar di database |
| Tiruan (offline) | `flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=false` | Di memori, kembali ke awal setiap app dimuat ulang | Demo yang harus selalu mulai dari kondisi sama |

Data Supabase **tidak** kembali sendiri setelah demo. Kalau butuh kondisi awal
yang persis sama untuk presentasi, pakai mode tiruan atau minta pemilik project
Supabase menjalankan ulang seed.

## Persiapan

```powershell
cd "D:\2. coolyeah\semester 5\tekber\project baru\stockisi"
flutter pub get
flutter analyze          # harus "No issues found!"
flutter test             # 143 test

# saat mengembangkan (debug, lebih lambat tapi ada hot reload)
flutter run -d chrome

# saat presentasi (release, jauh lebih mulus, tanpa hot reload)
flutter run -d chrome --release
```

Kalau Chrome bermasalah, cadangan: `flutter run -d edge` atau
`flutter emulators --launch Medium_Tablet` lalu `flutter run`.

Buka di jendela selebar ±390 px (mode HP di DevTools) supaya tata letak
terlihat seperti di perangkat.

## Akun

Kata sandi semua akun: `stockisi123`.

| NIK | Nama | Gudang | Status | Dipakai untuk |
| :--- | :--- | :--- | :--- | :--- |
| `210457` | Budi Santoso | WH01 Gudang Bahan Baku Sidoarjo | aktif | akun utama demo |
| `210512` | Rina Wulandari | WH01 | aktif | "operator lain" di gudang yang sama |
| `220118` | Siti Rahmawati | WH02 Gudang Barang Jadi Pasuruan | aktif | bukti data terpisah per gudang |
| `198803` | Agus Prasetyo | WH01 | nonaktif | bukti akun nonaktif ditolak |

Saat login pertama dari perangkat baru, muncul dialog **"Akun sedang dipakai"**
karena satu NIK hanya boleh aktif di satu perangkat. Pilih **Gunakan di sini**
untuk memindahkan sesi. Ini fitur, bukan error.

## Dokumen untuk tiap cabang

Semua nomor di bawah milik WH01, jadi terlihat oleh Budi dan Rina.

| Nomor | Cabang yang ditunjukkan |
| :--- | :--- |
| `PO-2611-0048` | RCV baru, 3 item Pending. Paling cepat untuk alur submit lengkap |
| `PO-2611-0041` | RCV baru, 4 item Pending |
| `PO-2611-0043` | RCV dengan progres Partial "3 dari 5 item terpenuhi"; sisa BRG-0012 24 PCS dan BRG-0015 60 SAK |
| `PO-2611-0046` | RCV baru, dipakai untuk "dokumen sudah diproses operator lain" |
| `BON-2611-0014` | INT baru, 4 item |
| `BON-2611-0012` | INT dengan progres Partial (1 dari 4 item sudah Selesai; BRG-0012 tersisa 8) |
| `BON-2611-0018` | INT batas stok: gas argon diminta 30 TBG, saldo 24 TBG |

Dokumen gudang lain: `PO-2611-0052` milik WH02. Tidak akan muncul untuk Budi.
Dokumen SUBMITTED: `PO-2610-0031`, `PO-2610-0034`, `BON-2610-0019`, dan
`PO-2611-0049` (WH02).

## Urutan demo (±8 menit)

**1. Masuk dan konteks (45 detik)**

- Splash → Login. Masukkan NIK `198803` / `stockisi123` → tampil "Akun Anda
  nonaktif". NIK tetap ada di kolom, hanya kata sandi yang dikosongkan.
- Ganti ke `210457` / `stockisi123` → kalau muncul "Akun sedang dipakai",
  pilih **Gunakan di sini** → masuk ke tab Dokumen.
- Sebutkan: aplikasi memakai Supabase (Postgres + Auth + RPC), bukan data
  tiruan. RLS membatasi setiap operator ke gudangnya.

**2. Daftar Dokumen (60 detik)**

- Tunjukkan segmen RCV / INT, pencarian, dan kelompok "Perlu diproses" /
  "Selesai".
- Buka `PO-2611-0043` → kartu menampilkan progres Partial dan sisa tiap item.

**3. Alur Receiving sampai submit (2 menit)**

- Buka `PO-2611-0048`.
- Tekan Scan QR → di browser tanpa izin kamera, aplikasi menawarkan input
  manual. Ini cabang kegagalan yang memang dirancang.
- Input manual satu barang, lalu coba kuantitas melebihi sisa → ditolak dengan
  pesan yang menyebut batasnya.
- Lengkapi semua item sampai status Selesai.
- Ringkasan → coba Submit tanpa nomor surat jalan → ditolak.
- Isi nomor surat jalan → Submit → berhasil, muncul nomor transaksi.

**4. Bukti datanya berubah (60 detik)**

- Buka tab **Kartu Stok** → cari barang yang tadi diterima → saldo bertambah.
- Buka detail barang → riwayat mutasi: kategori Receiving, tanggal, nomor
  dokumen, nomor transaksi, dan NIK operator pemroses.
- Tekan **Label QR** → QR berisi `kode|satuan|gudang`, misalnya
  `BRG-0004|PAIL|WH01`. Hanya tampil di layar, tanpa pencetakan (laporan 2.2.5).

**5. Riwayat (45 detik)**

- Buka tab **Riwayat** → transaksi yang baru disubmit muncul paling atas.
- Ketuk → header transaksi, surat jalan, operator (nama + NIK), dan tabel item.
  Baris milik operator lain juga menampilkan nama berkat policy 0007.

**6. Cabang "tidak mulus" (90 detik, pilih dua)**

- **Batas stok:** buka `BON-2611-0018`, input argon 30 TBG → ditolak,
  "Maksimal 24 TBG" (saldo hanya 24).
- **Draf bertahan:** buka `PO-2611-0041`, input satu barang, tekan kembali →
  **Simpan draf** → muat ulang halaman (F5) → buka dokumen lagi → input
  sebelumnya muncul dan muncul pesan "Melanjutkan draf".
- **Dokumen diproses operator lain:** buka `PO-2611-0046` di jendela Budi,
  lalu di jendela incognito login sebagai Rina dan submit dokumen itu. Kembali
  ke jendela Budi dan tekan Submit → dialog "Dokumen sudah diproses operator
  lain", draf dibuang, kembali ke daftar.
- **Partial:** buka `PO-2611-0043`, lengkapi sisa dua item, lalu pilih
  **Simpan sebagai Partial** → dokumen tetap terbuka dengan progres baru.
  Ulangi dengan **Tandai Selesai** untuk menutup dokumen.

**7. Hapus dan arsip (75 detik)**

Bukti operasi **Delete** yang diminta asdos. Dua hal yang sengaja dibedakan.

- Hapus draf: buka `BON-2611-0014`, input satu barang, tekan kembali →
  **Simpan draf**. Di daftar, kartu itu menampilkan pil **Ada draf** dan tombol
  teks **Hapus draf**.
- Tekan **Hapus draf** → dialog "Hapus draf?" menjelaskan bahwa dokumen, stok,
  dan riwayat tidak berubah → konfirmasi → muncul "Draf BON-2611-0014
  dihapus.", pil dan tombolnya hilang.
- Sebutkan: ini `DELETE` sungguhan pada tabel `transaction_drafts` milik
  operator sendiri, bukan sembunyikan baris.
- Arsip: buka `BON-2611-0016` (dokumen yang belum dipakai di langkah lain;
  ikon arsip disembunyikan kalau ada input yang belum disimpan) → ikon arsip di
  kanan atas → dialog **Arsipkan dokumen?** → **Arsipkan**.
- Kembali di daftar: `BON-2611-0016` pindah ke kelompok **Diarsipkan** di
  bawah. Tekan **Pulihkan** → dokumen kembali ke "Perlu diproses".
- Sebutkan: transaksi yang sudah disubmit, mutasi stok, dan audit **tidak**
  punya tombol hapus, karena itu bukti serah terima barang.

**8. Profil dan keluar (30 detik)**

- Tunjukkan nama, NIK, gudang, dan tombol **Aktivitas** (jejak masuk, klaim,
  submit, hapus draf, arsip, dan keluar).
- Logout dengan draf yang masih tersimpan → dialog menyebut nomor dokumen yang
  punya draf. Draf tidak dihapus.

## Lampiran: nomor dokumen di mode tiruan

Seed tiruan berbeda sedikit dari seed Supabase. Kalau demo dijalankan dengan
`--dart-define=STOCKISI_USE_SUPABASE=false`:

| Keperluan | Supabase (bawaan) | Tiruan |
| :--- | :--- | :--- |
| Batas stok INT | `BON-2611-0018`, argon diminta 30 TBG dari saldo 24 | `BON-2611-0016` |
| Arsip dokumen | `BON-2611-0016` | `PO-2611-0041` |
| Draf yang sudah ada sejak awal | tidak ada, buat dulu | `BON-2611-0014` dan `PO-2611-0043` |

Dokumen RCV `PO-2611-0041`, `PO-2611-0043`, `PO-2611-0046`, dan `PO-2611-0048`
bernomor sama di kedua mode, begitu juga `BON-2611-0012` dan `BON-2611-0014`.

## Kalau ditanya

| Pertanyaan | Jawaban singkat |
| :--- | :--- |
| Datanya dari mana? | Supabase: Postgres dengan RLS per gudang, Auth untuk sesi, dan RPC `submit_transaction` untuk submit atomik |
| Berapa layar? | 13 layar sesuai Tabel 2.1 laporan, semuanya sudah jalan, plus sub-layar Aktivitas |
| Kenapa tidak ada kunci dokumen 15 menit? | Kunci 15 menit dari aplikasi lama tidak dibawa. Yang ada klaim 5 menit untuk mengurangi tabrakan, dan submit tetap memeriksa versi dokumen |
| Kenapa tidak ada tombol cetak label? | Laporan 2.2.5 menyatakan pencetakan di luar cakupan |
| Kalau dua operator membuka dokumen yang sama? | Diperiksa saat submit. Kalau sudah berubah atau selesai, operator diberi pesan dan drafnya dibuang |
| Di mana draf disimpan? | Di Supabase, tabel `transaction_drafts` dan `transaction_draft_items`. Draf bertahan setelah refresh dan bisa dilihat dari perangkat lain milik akun yang sama |
| Kalau draf dihapus, datanya hilang? | Yang hilang hanya baris draf. Dokumen, stok, riwayat, dan transaksi tidak berubah, karena draf belum pernah menyentuh stok |
| Kenapa tidak semua bisa dihapus? | Transaksi, mutasi stok, dan audit adalah bukti serah terima barang. Yang bisa dihapus operator: draf miliknya sendiri (DELETE) dan arsip dokumen (soft delete yang bisa dipulihkan) |
| Kalau internet mati? | Setiap layar punya state gagal + Coba lagi. Untuk demo tanpa internet, jalankan dengan `--dart-define=STOCKISI_USE_SUPABASE=false` |
| Kekurangan yang masih ada? | Uji otomatis 143 test memakai data tiruan; RPC, RLS, dan alur layar mode Supabase diuji manual ke project asli. Perangkat Android fisik belum diuji. Rincian di `docs/HANDOFF.md` bagian 8 |

## Kalau ada yang tidak beres

| Gejala | Kemungkinan | Yang dilakukan |
| :--- | :--- | :--- |
| Login gagal "NIK atau kata sandi salah" padahal benar | Edge Function atau akun seed belum ada | Cek `supabase functions list`, jalankan ulang `0005_seed_accounts.sql` |
| Semua layar error "Tidak dapat terhubung" | Project Supabase pause atau internet mati | Buka dashboard Supabase, atau jalankan mode tiruan |
| Riwayat menampilkan operator kosong | Migrasi `0007_profiles_read_warehouse.sql` belum jalan | Jalankan migrasi itu |
| Submit gagal "dokumen sudah berubah" | Ada operator lain yang submit lebih dulu | Muat ulang daftar, buka dokumen lagi |
