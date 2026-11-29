# Handoff Stockisi — Tahap 6

Dokumen ini dipakai untuk menyerahkan aplikasi ke anggota yang akan
melanjutkan atau memverifikasi layer Supabase. Implementasi Supabase **sudah
ada** di repo; yang belum terjadi hanyalah perpindahan nilai bawaan ke
Supabase. Karena itu dokumen ini ditulis dari kontrak repository, aturan
bisnis, dan migrate yang ada — bukan dari layar.

HEAD saat pemeriksaan: `52b1a8d` (`test: sesuaikan seluruh test dengan desain
dan fitur baru`). Tanggal pemeriksaan: 2026-11-29.

## 1. Cara menjalankan dan memilih backend

Titik komposisi tunggal ada di `lib/main.dart`.

```bash
# Bawaan: delapan repository tiruan di memori, tanpa internet.
flutter run -d chrome

# Supabase:
flutter run -d chrome \
  --dart-define=STOCKISI_USE_SUPABASE=true \
  --dart-define=STOCKISI_SUPABASE_URL=https://btbwmdzffjquhfgvuesb.supabase.co \
  --dart-define=STOCKISI_SUPABASE_ANON_KEY=<anon-key>
```

`lib/config/supabase_config.dart` sudah berisi URL dan anon key bawaan, jadi
dua `dart-define` terakhir hanya dipakai kalau ingin menimpa. Nilai
`STOCKISI_USE_SUPABASE` bawaan adalah `false`. Komentar di
`supabase_config.dart:21` yang menyatakan nilai bawaan akan diubah ke `true`
sudah tidak sesuai dengan kondisi saat ini; perubahan itu **tidak** dilakukan
di Tahap 6 karena mengubah perilaku demo.

Service role key tidak pernah boleh masuk ke klien. Kunci itu hanya dipakai
Edge Function `login` lewat secret `SUPABASE_SERVICE_ROLE_KEY`.

Peta implementasi:

| Kontrak | Tiruan | Supabase |
| :--- | :--- | :--- |
| `AuthRepository` | `MockAuthRepository` | `SupabaseAuthRepository` |
| `ReferenceDocumentRepository` | `MockReferenceDocumentRepository` | `SupabaseReferenceDocumentRepository` |
| `DraftRepository` | `MockDraftRepository` | `LocalDraftRepository` |
| `TransactionRepository` | `MockTransactionRepository` | `SupabaseTransactionRepository` |
| `StockCardRepository` | `MockStockCardRepository` | `SupabaseStockCardRepository` |
| `AuditRepository` | `MockAuditRepository` | `SupabaseAuditRepository` |
| `DocumentClaimRepository` | `MockDocumentClaimRepository` | `SupabaseDocumentClaimRepository` |
| `SessionDeviceRepository` | `MockSessionDeviceRepository` | `SupabaseSessionDeviceRepository` |

`Repositories` di `lib/data/repositories/repositories.dart` membundel
kedelapan kontrak itu. Satu-satunya tempat mengganti implementasi adalah
`main.dart`; layar hanya membaca `Provider` dari `lib/app.dart`.

## 2. Kontrak repository

Semua repository bekerja atas nama operator yang sedang login. Layar tidak
pernah mengirim kode gudang; pembatasan gudang menjadi tanggung jawab
repository dan RLS.

| Repository | Janji yang harus dipenuhi |
| :--- | :--- |
| `auth_repository.dart` | `login(nik, password)` menyimpan sesi lalu mengembalikan `OperatorProfile`. `AuthException.invalidCredentials` dipakai untuk NIK tak terdaftar **dan** sandi salah (satu pesan yang sama), `inactiveAccount` untuk akun nonaktif, `DataUnavailableException` untuk gagal server. `restoreSession()` mengembalikan profil dari sesi tersimpan atau `null`, termasuk `null` untuk akun yang sudah dinonaktifkan. `logout()` menghapus sesi dan tidak gagal dari sisi layar. |
| `reference_document_repository.dart` | `getDocuments(type)` mengembalikan semua dokumen satu jenis di gudang operator, OPEN dan SUBMITTED, terbaru dulu. Tiap item sudah membawa `processedQuantity`; sisa dan progres dihitung tanpa panggilan lain. Gagal → `DataUnavailableException`. `getDocument(number)` mengembalikan dokumen terbaru; untuk INT tiap item sudah mengandung `availableStock`. Dokumen gudang lain → `NotFoundException`. |
| `draft_repository.dart` | `getDraft(number)` mengembalikan draf apa adanya, termasuk yang `basedOnVersion`-nya sudah basi (perbandingan dilakukan di layar). `getDocumentNumbersWithDraft()` dipakai penanda "Ada draf" dan peringatan logout. `saveDraft(draft)` menyimpan; `deleteDraft(number)` tidak gagal kalau draf tidak ada. Tempat simpan masih menunggu keputusan kelompok (lihat bagian 5). |
| `transaction_repository.dart` | `SubmitMode.keepOpen` = "Simpan sebagai Partial"; `SubmitMode.close` = "Tandai Selesai". `SubmitRequest` berisi `documentNumber`, `basedOnVersion`, `lines`, `vendorDeliveryNo` (wajib untuk RCV), dan `mode`. `submit()` atomik: stok ±, mutasi, riwayat, status dokumen, dan hapus draf berhasil semua atau tidak sama sekali. Status SUBMITTED dipakai kalau `close` atau semua sisa terpenuhi. Error: `rulesNotMet`, `documentAlreadySubmitted`, `documentChanged` (draf ikut dibuang), `DataUnavailableException` (draf tetap ada). `getHistory()` hanya transaksi SUBMITTED gudang operator, terbaru dulu. `getTransaction(number)` → `NotFoundException` untuk gudang lain. |
| `stock_card_repository.dart` | `searchItems(query)` mencocokkan kode/nama secara `contains` case-insensitive, mengembalikan barang gudang operator diurutkan per kode; query kosong = semua. `getItem(code)` mengembalikan saldo terbaru atau `NotFoundException`. `getMovements(code)` terbaru dulu, list kosong kalau belum ada mutasi. |
| `audit_repository.dart` | `recent({limit = 100})` mengembalikan jejak gudang operator, terbaru dulu. Baca saja; penulisan dilakukan trigger/RPC di database. |
| `document_claim_repository.dart` | `getClaim(number)` mengembalikan klaim masih berlaku atau `null` kalau kedaluwarsa. `claim(number)` berhasil kalau bebas, milik sendiri, atau sudah kedaluwarsa; gagal kalau dipegang operator lain. `release(number)` tidak gagal kalau bukan milik pemanggil. `activeClaims()` menandai kartu yang sedang dikerjakan orang lain. Klaim **bukan** pengganti validasi `version` saat submit. |
| `session_device_repository.dart` | Satu NIK hanya aktif di satu perangkat. `activeDevice(nik)`, `register(nik, deviceId, {force = false})` mengembalikan `false` kalau dipegang perangkat lain dan `force = false`, `unregister(...)` tidak gagal kalau sesi sudah hilang. |

Jenis error dan pesan siap tampil ada di
`lib/data/repository_exceptions.dart`. Layar tidak perlu merangkai pesan
teknis dari database.

## 3. Aturan bisnis yang harus ditegakkan database/RPC

Klien sudah menerapkan aturan yang sama di `lib/data/transaction_rules.dart`
dan `MockBackend.applySubmit`. Jalur Supabase memindahkan sebagian besar
validasi ke RPC `submit_transaction`; klien hanya memetakan kode error dan
menyiapkan `availableStock` untuk INT.

### Status item

| Kondisi | Status | Label |
| :--- | :--- | :--- |
| Sisa 0 sejak awal | `fulfilled` | Sudah terpenuhi |
| Belum ada input | `pending` | Belum |
| `markedUnavailable`, atau `0 < input < sisa` | `partial` | Parsial |
| `input = sisa` | `complete` | Selesai |

### Kuantitas

- Harus lebih dari 0.
- Tidak boleh melebihi sisa dokumen (`ordered - processed`).
- Untuk INT, tidak boleh melebihi `availableStock` item di gudang operator.
- Pesan penolakan menyebut batas dan satuan, misalnya
  `Melebihi sisa dokumen. Maksimal 1000 PCS.`.

### Submit

- Ditolak kalau masih ada item `pending`.
- RCV wajib memiliki `vendorDeliveryNo`; nomor surat jalan disimpan per
  transaksi, bukan per dokumen, karena satu PO bisa dikirim beberapa kali.
- Setiap item bersisa wajib punya baris input. Baris "Tidak tersedia" boleh
  berisi kuantitas 0 dengan `markedUnavailable = true`; baris ini tidak
  membuat stok berubah.
- `basedOnVersion` harus sama dengan versi dokumen saat ini. Kalau beda,
  jawabannya `documentChanged` dan draf operator dibuang.
- Dokumen yang sudah SUBMITTED diberi `documentAlreadySubmitted`.
- Semua validasi selesai **sebelum** mutasi apa pun. RPC berjalan dalam satu
  transaksi database.
- `mode = close` atau semua sisa terpenuhi → dokumen SUBMITTED. Kalau tidak,
  dokumen tetap OPEN dan progresnya terlihat di daftar.
- Setelah submit berhasil: nomor transaksi
  `TRX-{RCV|INT}-{yyMMdd}-{4 digit}`, stok bertambah untuk RCV dan berkurang
  untuk INT, mutasi dan audit dicatat, versi dokumen naik 1, klaim dilepas,
  draf dihapus.

### Operasional

- Klaim dokumen berlaku 5 menit. Klaim yang kedaluwarsa dianggap bebas.
- Satu NIK hanya boleh aktif di satu perangkat; tindakan memaksa tercatat di
  audit sebagai `force_session`.
- Ayat `login`, `logout`, `claim`, `release`, `submit`, `mark_unavailable`,
  dan `force_session` dikenal di model `AuditEvent`. Migrasi yang ada hanya
  menulis `claim`, `release`, `force_session`, dan `submit`. Edge Function
  `login` dan `SupabaseAuthRepository.logout` belum menulis audit login/logout.
- `MockBackend` menyimpan klaim di memori dan tidak memiliki pembersih
  `pg_cron`; tidak ada migrasi `pg_cron` di repo.

## 4. Pemetaan model ke tabel laporan 2.7

Delapan tabel utama: `warehouses`, `profiles`, `items`, `stocks`,
`reference_documents`, `reference_document_items`, `transactions`,
`transaction_items`. Tiga tabel operasional: `audit_events`,
`document_claims`, `active_sessions`.

| Model (`lib/models/`) | Tabel/kolom |
| :--- | :--- |
| `operator_profile.dart` | `profiles` (`nik`, `name`, `warehouse_code`, `is_active`) + `warehouses.name` → `warehouseName`. |
| `stock_item.dart` | `items` (`code`, `name`, `uom`, `warehouse_code`, `rack_number`) + `stocks.quantity` → `balance`. |
| `reference_document.dart` (dokumen) | `reference_documents`. `counterparty` = vendor RCV atau tujuan INT. `status` = OPEN/SUBMITTED. Perlu kolom **`version`**; ini bukan kolom di tabel laporan 2.7. |
| `reference_document.dart` (item) | `reference_document_items`. Perlu kolom **`processed_quantity`** ↔ `processedQuantity`. `itemName`, `uom`, `rackNumber` berasal dari join `items`. `availableStock` **bukan** kolom; dihitung repository untuk INT. |
| `transaction_record.dart` (transaksi) | `transactions`. Perlu kolom **`vendor_delivery_no`** dan **`closed_document`**. `operatorNik`/`operatorName` berasal dari join `profiles`. |
| `transaction_record.dart` (baris) | `transaction_items`. Perlu kolom **`marked_unavailable`**. `item_name`, `uom`, `rack_number` adalah salinan di tabel transaksi. |
| `stock_movement.dart` | Bukan tabel. Diturunkan dari `transaction_items` + `transactions` + `profiles`; `operatorNik` dibaca langsung, `balanceAfter` dihitung mundur dari `stocks.quantity`. |
| `draft.dart` | Bukan salah satu tabel di atas. Berisi `documentNumber`, `basedOnVersion`, `lines`, `updatedAt`; `DraftLine` berisi `quantity` dan `markedUnavailable`. |
| `audit_event.dart`, `document_claim.dart` | `audit_events` dan `document_claims`. |
| `document_type.dart` | Enum `RCV`/`INT` dan OPEN/SUBMITTED ↔ enum SQL `document_type`, `document_status`. |

Enum SQL lain: `item_status` (`PENDING`, `PARTIAL`, `COMPLETE`,
`FULFILLED`). Status UI saat ini dihitung di klien dengan `itemStatusOf`,
bukan dibaca dari kolom itu.

## 5. Status draf — masih menunggu keputusan kelompok

`docs/CONTEXT.md` bagian 8 masih membuka dua pilihan:

1. draf disimpan di perangkat sesuai teks laporan §2.2.3/§2.3 butir 2;
2. draf disimpan di Supabase sebagai transaksi berstatus `DRAFT`.

Kode saat ini memakai **pilihan pertama**, dan hanya di memori per NIK
(`lib/data/local/local_draft_repository.dart`): draf hilang saat aplikasi
ditutup. Jalur tiruan juga menyimpan draf di memori `MockBackend`. Tidak ada
tabel `drafts` maupun nilai `DRAFT` di enum `document_status`.

Keputusan ini belum diambil kelompok dan sengaja tidak diubah di Tahap 6,
karena mengubah cakupan dan alur. Bila kelompok memilih opsi Supabase,
`tabel transaksi berstatus DRAFT` harus ditambahkan migrasi baru dan
`DraftRepository` diganti di `main.dart`; tampilan tidak perlu berubah.

## 6. Kondisi Supabase yang sudah ada

### Migrasi (`supabase/migrations/`)

| Berkas | Isi |
| :--- | :--- |
| `0001_schema.sql` | 8 tabel laporan + 3 tabel operasional, enum, index, constraint saldo `>= 0`, dan `processed <= ordered`. |
| `0002_rls.sql` | Deny by default. Hanya `SELECT` untuk `authenticated`; `anon` tidak punya akses. `current_warehouse()` membatasi `warehouses`, `items`, `stocks`, `reference_documents`, `transactions`, `audit_events`; tabel anak dibatasi lewat `exists` ke induknya. |
| `0003_private_helpers.sql` | Memindahkan `current_profile()`/`current_warehouse()` ke schema `private`, menulis ulang policy, lalu menghapus versi `public` supaya tidak terekspos sebagai RPC. |
| `0004_rpc.sql` | `SECURITY DEFINER`, `search_path = public`, execute hanya untuk `authenticated`. Berisi `claim_document`, `release_document`, `start_session`, dan `submit_transaction`. |
| `0005_seed_accounts.sql` | Gudang WH01/WH02 dan empat akun. Sandi semua `stockisi123`. |
| `0006_seed_data.sql` | 15 barang WH01 + 4 WH02, saldo awal, 12 dokumen, 6 transaksi historis, item transaksi, lalu saldo disesuaikan dari RCV − INT. |

Akun seed:

| NIK | Nama | Gudang | Status |
| :--- | :--- | :--- | :--- |
| `210457` | Budi Santoso | WH01 | aktif — akun utama demo |
| `210512` | Rina Wulandari | WH01 | aktif — operator lain di gudang sama |
| `198803` | Agus Prasetyo | WH01 | nonaktif |
| `220118` | Siti Rahmawati | WH02 | aktif |

Akun Auth memakai email sintetis `NIK@stockisi.local`. `0005` mengurus
`email_confirmed_at`, token bukan NULL, dan baris `auth.identities` supaya
`signInWithPassword` bisa dipakai.

### RPC

- `claim_document(p_document_number)`: cek login, dokumen ada dan segudang,
  `select ... for update`; klaim orang lain yang belum kedaluwarsa →
  `granted = false` + nama pemegang; TTL 5 menit; audit `claim` hanya kalau
  sebelumnya belum ada klaim.
- `release_document(p_document_number)`: hapus klaim milik sendiri saja;
  audit `release` kalau ada baris terhapus.
- `start_session(p_device_id, p_force = false)`: kunci baris
  `active_sessions`; perangkat lain tanpa `force` → `granted = false` +
  `other_device_id`; audit `force_session` kalau sesi dipindah.
- `submit_transaction(p_document_number, p_based_on_version, p_lines,
  p_vendor_delivery_no, p_mode)`: satu transaksi database. Urutan validasi:
  `NOT_SIGNED_IN → NOT_FOUND → ALREADY_SUBMITTED → DOCUMENT_CHANGED → surat
  jalan → semua baris → batas qty → stok INT`. Baris `p_lines` memakai
  `item_code`, `quantity`, `marked_unavailable`. Kode error dipetakan di
  `SupabaseTransactionRepository`; `RULES_NOT_MET: ...` diteruskan sebagai
  pesan validasi.

`supabase/functions/login/index.ts` menerima POST `{nik, password}`,
memakai service role key untuk mencari `profiles` by NIK, menolak akun
nonaktif dengan 403 `inactive`, memanggil `signInWithPassword`, lalu
mengembalikan `access_token`, `refresh_token`, `expires_at`, dan profil.
Sandi salah atau NIK tak ditemukan sama-sama 401 `invalid`. Error lain 500
`unavailable`.

Implementasi klien:

| Berkas | Catatan |
| :--- | :--- |
| `supabase_auth_repository.dart` | Memanggil Edge Function `login`, memasang sesi lewat `client.auth.setSession`, menyimpan NIK di `SessionStore`, dan menolak profil nonaktif saat restore. |
| `supabase_reference_document_repository.dart` | Select dokumen + item + `items`, urut `document_date` desc. `_withStock` mengisi `availableStock` INT dari `stocks.quantity`. Tidak ada filter gudang di klien karena RLS. |
| `supabase_transaction_repository.dart` | Memanggil RPC `submit_transaction` lalu `getTransaction(number)`. |
| `supabase_stock_card_repository.dart` | Kartu stok dari `items` + `stocks`; mutasi dari `transaction_items` join `transactions` + `profiles`, hanya `quantity > 0`; saldo setelah mutasi dihitung mundur. |
| `supabase_audit_repository.dart` | Baca `audit_events`, urut `at` desc, dibatasi `limit`. |
| `supabase_document_claim_repository.dart` | Baca `document_claims`; klaim/release via RPC; `activeClaims()` menyaring `expires_at > now()`. |
| `supabase_session_device_repository.dart` | Baca `active_sessions`; daftar via RPC `start_session`; `unregister` sengaja no-op karena sesi berakhir saat `signOut`. |

Belum diverifikasi dalam Tahap 6: koneksi langsung ke project Supabase,
deploy Edge Function, udara RLS/RPC di lingkungan kelompok, dan alur Android.
Yang diuji di browser memakai backend tiruan.

## 7. Daftar layar dan data untuk tangkapan layar laporan §2.6

Bagian §2.6 laporan kosong (hanya judul), jadi ini daftar siap pakai untuk
mengambil tangkapan layar. Nomor mengikuti Tabel 2.1; `Splash`, `Profil`, dan
`Aktivitas` adalah layar tambahan di luar daftar 13 bila laporan tidak
memasukkannya.

| No. | Layar / berkas | Kondisi data yang perlu disiapkan |
| :--- | :--- | :--- |
| 1 | Splash — `screens/splash_screen.dart` | Buka app dengan sesi tersimpan dan tanpa sesi; tampil minimal 700 ms. |
| 2 | Masuk — `screens/login_screen.dart` | Form kosong untuk state awal; NIK `210457` + sandi `stockisi123` untuk sukses; `198803` untuk akun nonaktif; sandi salah untuk pesan umum. |
| 3 | Daftar Dokumen — `screens/documents/document_list_screen.dart` | Login sebagai Budi. Siapkan RCV OPEN (`PO-2611-0048`), RCV Partial + berdraf (`PO-2611-0043`), RCV diproses operator lain (`PO-2611-0046`), INT OPEN + draf (`BON-2611-0014`), dan minimal satu SUBMITTED di grup "Selesai". |
| 4 | Detail Transaksi — `screens/documents/transaction_detail_screen.dart` | Buka `PO-2611-0048` saat masih OPEN: 3 item Belum. Buka `PO-2611-0043` untuk progres "3 dari 5 item terpenuhi" dan lanjut draf. |
| 5 | Pencarian/scan QR — `screens/documents/scanner_screen.dart` dan sheet di `transaction_sheets.dart` | Kamera tersedia, izin ditolak, dan kamera tidak ada. QR contoh `BRG-0004|PAIL|WH01`. Baris kuantitas 1001 untuk `BRG-0002` (target 1000) memperlihatkan pesan batas. |
| 6 | Ringkasan — `screens/documents/transaction_summary_screen.dart` | Detail terisi sebagian untuk peringatan Pending; RCV dengan surat jalan kosong; RCV dengan 1 Selesai + 2 Parsial; INT dengan baris "Tidak tersedia". |
| 7 | Konfirmasi Submit — dialog di Ringkasan | Tanpa Partial: "Submit transaksi?" (Batal/Submit). Ada Partial: "Ada n item Parsial" (Simpan sebagai Partial / Tandai Selesai / Batal). Setelah submit: dialog sukses berisi nomor `TRX-RCV-261129-0010` dan tombol kembali ke daftar. |
| 8 | Kartu Stok — `screens/stock/stock_card_list_screen.dart` | Cari `BRG-0004` (nama/kode), kata kunci tanpa hasil, dan state kosong gudang tanpa barang. Setelah submit RCV, saldo `BRG-0004` berubah dari 14 ke 26 PAIL. |
| 9 | Detail Kartu Stok — `screens/stock/stock_card_detail_screen.dart` | Buka `BRG-0004`: saldo 26 PAIL, rak C-01-02, WH01, dan tiga mutasi (RCV terbaru, INT lama). Siapkan item tanpa mutasi untuk state kosong. |
| 10 | Label QR — `screens/stock/qr_label_screen.dart` | Buka `BRG-0004`: QR, payload `BRG-0004|PAIL|WH01`, satuan PAIL, gudang WH01, rak C-01-02, dan catatan tanpa pencetakan. |
| 11 | Riwayat — `screens/history/history_list_screen.dart` | Transaksi SUBMITTED WH01 dikelompokkan per bulan: `TRX-RCV-261129-0010` (dokumen ditutup), `TRX-INT-261119-0009` (masih terbuka), `TRX-RCV-261118-0008`. Gudang tanpa transaksi untuk state kosong. |
| 12 | Detail Riwayat — `screens/history/history_detail_screen.dart` | Buka `TRX-RCV-261129-0010`: nomor transaksi, dokumen acuan, waktu, operator Budi Santoso (210457), gudang WH01, surat jalan RCV, dan tiga baris item. Buka `TRX-INT-261119-0009` untuk badge "Dokumen masih terbuka". |
| 13 | Profil — `screens/profile/profile_screen.dart` | Profil Budi WH01 dengan tombol Aktivitas dan Logout. Klik Logout saat ada draf (`BON-2611-0014`, `PO-2611-0043`) untuk dialog peringatan. |
| Tambahan | Aktivitas — `screens/profile/activity_screen.dart` | Setelah submit: entri `release`, `submit`, dan `claim` terbaru dikelompokkan per tanggal. |

Catatan pengambilan gambar: jalankan dengan backend tiruan supaya data seed
dapat diulang. Untuk tangkapan yang melibatkan stok berubah, lakukan submit
RCV `PO-2611-0048` lebih dulu, lalu buka Kartu Stok/Riwayat. Daftar Kartu
Stok dan Riwayat menyimpan hasil muat di memori; setelah submit, muat ulang
lewat tarik-turun atau buka satu detail lalu kembali supaya angka terbaru
tampil.

## 8. Bukti Tahap 6 dan temuan

### Verifikasi otomatis

| Pemeriksaan | Hasil |
| :--- | :--- |
| `git pull --rebase` | Already up to date. |
| `flutter analyze --no-pub` | No issues found! |
| `flutter test --no-pub` | **135 test lulus.** |
| `flutter build web --release --no-pub` | Berhasil, `√ Built build\web` (122,2 s). |

Flag `--no-pub` dipakai karena `flutter analyze`/`flutter test` tanpa flag itu
memanggil `pub get` dan gagal di mesin ini dengan pesan "Building with plugins
requires symlink support. Please enable Developer Mode...". `pub get` juga
mengubah `pubspec.lock` (`intl` 0.20.2 → 0.20.3 dan beberapa paket lain);
berkas itu sudah dikembalikan ke isi commit.

### Penelusuran browser

Build web disajikan di `http://127.0.0.1:8765/` dan dibuka di Chrome.

| Babak | Yang terlihat |
| :--- | :--- |
| Masuk | Kolom kosong → "NIK wajib diisi."/"Kata sandi wajib diisi."; sandi salah → "NIK atau kata sandi salah." dengan NIK tetap terisi; NIK `198803` → "Akun Anda nonaktif. Hubungi admin gudang."; `210457` → tab Dokumen. |
| Memilih dokumen | Dua grup "Perlu diproses · 4" dan "Selesai · 3"; pencarian `tidak-ada` → "Tidak ada dokumen yang cocok" + tombol hapus; kartu SUBMITTED → "PO-2610-0038 sudah selesai dan tidak bisa diproses lagi." |
| Menginput barang | Manual `BRG-0004` 12/12 → progres 1 dari 3; kuantitas 1001 untuk target 1000 → "Melebihi sisa dokumen. Maksimal 1000 PCS."; keluar dengan input → dialog "Simpan sebagai draf" → penanda "Ada draf" → dibuka lagi dengan "Melanjutkan draf"; "Tandai tidak tersedia" mengubah status jadi Parsial. |
| Ringkasan dan submit | Pending → "Periksa semua item dulu."; surat jalan kosong → "Nomor surat jalan vendor wajib diisi."; semua terisi → dialog konfirmasi → sukses `TRX-RCV-261129-0010`, dokumen pindah ke "Selesai". Partial → dialog pilihan. Dokumen `PO-2611-0046` sengaja diproses operator lain saat submit → "Dokumen ini sudah diselesaikan operator lain. Draf Anda dibuang." + dokumen jadi Selesai. |
| Cek stok dan QR | `BRG-0004` dari 14 menjadi 26 PAIL; detail memuat "RCV 29 Nov 2026 ... +12 saldo 26"; Label QR memuat payload `BRG-0004|PAIL|WH01` dan catatan tanpa pencetakan. Pencarian tanpa hasil di Kartu Stok memakai state "Barang tidak ditemukan". |
| Meninjau riwayat | Setelah membuka satu detail riwayat, `TRX-RCV-261129-0010` muncul di grup November 2026; detail memuat operator dan daftar item. |
| Keluar | Profil → Aktivitas menampilkan `release`, `submit`, `claim`; Logout → "Ada draf yang belum disubmit" berisi `BON-2611-0014` dan `PO-2611-0043` → "Tetap logout" → `#/login`. |

Layar Scan QR tidak bisa diselesaikan lewat kamera di lingkungan ini
(browser tidak memberi izin kamera, sehingga layar tetap menampilkan
"Menyiapkan kamera..."). Cabangnya tetap tidak buntu: tombol "Input manual"
selalu tersedia, dan `test/scanner_screen_test.dart` menguji izin ditolak,
kamera tidak ada, format QR salah, barang gudang lain, dan barang tidak ada
di dokumen.

### Temuan yang tidak diubah di Tahap 6

- `docs/DEMO.md` sudah usang: masih menyebut `cd stockisi`, repo lama
  `stockish/`, 126 test, tidak adanya layer Supabase, dan "tidak ada kunci
  dokumen 15 menit". Sekarang kunci dokumen ada sebagai klaim 5 menit, layer
  Supabase ada, dan jumlah test 135. Alur "segmen + filter status" juga sudah
  berubah menjadi dua grup tanpa chip filter.
- `docs/PENGEMBANGAN-UI.md` sudah usang: masih menyebut pekerjaan D1–D4 sebagai
  rencana, padahal desain ulang selesai di `PROGRESS.md`. Tujuh temuan visualnya
  menggambarkan kode sebelum desain ulang.
- Sisa penyeragaman visual dari `PROGRESS.md`: sheet, Splash, dan Label QR
  belum memakai bahasa desain baru. Tidak ada perubahan kode di Tahap 6.
- `CONTEXT.md` §4.2 masih menyatakan "Tidak ada mekanisme kunci dokumen",
  sedangkan implementasi dan RPC memakai klaim dokumen. Ini tercatat sebagai
  ketidaksesuaian dokumen, bukan alur buntu.
- Jalur Supabase belum dijalankan dengan kredensial nyata; tidak ada klaim
  bahwa RLS, RPC, atau Edge Function sudah terverifikasi di project kelompok.
- Tidak ada package baru di Tahap 6.
