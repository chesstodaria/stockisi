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
flutter test             # 139 test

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

## Urutan demo (±7 menit)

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

**7. Profil dan keluar (30 detik)**

- Tunjukkan nama, NIK, gudang, dan tombol **Aktivitas** (jejak masuk, klaim,
  dan submit).
- Logout dengan draf yang masih tersimpan → dialog menyebut nomor dokumen yang
  punya draf. Draf tidak dihapus.

## Kalau ditanya

| Pertanyaan | Jawaban singkat |
| :--- | :--- |
| Datanya dari mana? | Supabase: Postgres dengan RLS per gudang, Auth untuk sesi, dan RPC `submit_transaction` untuk submit atomik |
| Berapa layar? | 13 layar sesuai Tabel 2.1 laporan, semuanya sudah jalan, plus sub-layar Aktivitas |
| Kenapa tidak ada kunci dokumen 15 menit? | Kunci 15 menit dari aplikasi lama tidak dibawa. Yang ada klaim 5 menit untuk mengurangi tabrakan, dan submit tetap memeriksa versi dokumen |
| Kenapa tidak ada tombol cetak label? | Laporan 2.2.5 menyatakan pencetakan di luar cakupan |
| Kalau dua operator membuka dokumen yang sama? | Diperiksa saat submit. Kalau sudah berubah atau selesai, operator diberi pesan dan drafnya dibuang |
| Di mana draf disimpan? | Di perangkat (`flutter_secure_storage`), per NIK. Tetap ada setelah app ditutup |
| Kalau internet mati? | Setiap layar punya state gagal + Coba lagi. Untuk demo tanpa internet, jalankan dengan `--dart-define=STOCKISI_USE_SUPABASE=false` |
| Kekurangan yang masih ada? | Uji otomatis memakai data tiruan; RPC/RLS diuji manual. Rincian di `docs/HANDOFF.md` bagian 8 |

## Kalau ada yang tidak beres

| Gejala | Kemungkinan | Yang dilakukan |
| :--- | :--- | :--- |
| Login gagal "NIK atau kata sandi salah" padahal benar | Edge Function atau akun seed belum ada | Cek `supabase functions list`, jalankan ulang `0005_seed_accounts.sql` |
| Semua layar error "Tidak dapat terhubung" | Project Supabase pause atau internet mati | Buka dashboard Supabase, atau jalankan mode tiruan |
| Riwayat menampilkan operator kosong | Migrasi `0007_profiles_read_warehouse.sql` belum jalan | Jalankan migrasi itu |
| Submit gagal "dokumen sudah berubah" | Ada operator lain yang submit lebih dulu | Muat ulang daftar, buka dokumen lagi |
