# Handoff Stockisi — Tahap 6

Dokumen ini dipakai untuk menyerahkan aplikasi ke anggota yang akan
melanjutkan atau memverifikasi layer Supabase. Implementasi Supabase **sudah
ada dan sudah dipakai sebagai bawaan** di repo ini. Karena itu dokumen ini
ditulis dari kontrak repository, aturan bisnis, dan migrasi yang ada — bukan
dari layar.

Diperbarui 2026-12-16: isi folder `stockisi/` di repo asal
`chesstodaria/Stockish` (commit `353e644`) disalin ke repo ini setelah
pekerjaan hapus/arsip dan audit login/logout selesai. Migrasi dari repo asal
bernomor `0009`–`0013` di sini karena `0007` dan `0008` sudah dipakai.

## 1. Cara menjalankan dan memilih backend

Titik komposisi tunggal ada di `lib/main.dart`.

```bash
# Bawaan: Supabase (Postgres + Auth + RPC).
flutter run -d chrome

# Data tiruan di memori, tanpa internet:
flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=false
```

`lib/config/supabase_config.dart` sudah berisi URL dan anon key bawaan, jadi
`STOCKISI_SUPABASE_URL` dan `STOCKISI_SUPABASE_ANON_KEY` hanya dipakai kalau
ingin menimpa. Nilai `STOCKISI_USE_SUPABASE` bawaan adalah `true` sejak
2026-12-16.

Service role key tidak pernah boleh masuk ke klien. Kunci itu hanya dipakai
Edge Function `login` lewat secret `SUPABASE_SERVICE_ROLE_KEY`.

Peta implementasi:

| Kontrak | Tiruan | Supabase |
| :--- | :--- | :--- |
| `AuthRepository` | `MockAuthRepository` | `SupabaseAuthRepository` |
| `ReferenceDocumentRepository` | `MockReferenceDocumentRepository` | `SupabaseReferenceDocumentRepository` |
| `DraftRepository` | `MockDraftRepository` | `SupabaseDraftRepository` |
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
| `reference_document_repository.dart` | `getDocuments(type)` mengembalikan dokumen satu jenis di gudang operator yang **belum diarsipkan**, OPEN dan SUBMITTED, terbaru dulu. Tiap item sudah membawa `processedQuantity`; sisa dan progres dihitung tanpa panggilan lain. Gagal → `DataUnavailableException`. `getDocument(number)` mengembalikan dokumen terbaru; untuk INT tiap item sudah mengandung `availableStock`; dokumen gudang lain atau sudah diarsipkan → `NotFoundException`. `getArchivedDocuments(type)` mengembalikan dokumen arsip. `archiveDocument(number)`/`restoreDocument(number)` mengubah `archived_at` lewat RPC; penolakan karena keadaan data memakai `ConflictException`. |
| `draft_repository.dart` | `getDraft(number)` mengembalikan draf apa adanya, termasuk yang `basedOnVersion`-nya sudah basi (perbandingan dilakukan di layar). `getDocumentNumbersWithDraft()` dipakai penanda "Ada draf" dan peringatan logout. `saveDraft(draft)` menyimpan ke tabel `transaction_drafts`; `deleteDraft(number)` menghapus barisnya sungguhan (audit `delete_draft`) dan tidak gagal kalau draf tidak ada. |
| `transaction_repository.dart` | `SubmitMode.keepOpen` = "Simpan sebagai Partial"; `SubmitMode.close` = "Tandai Selesai". `SubmitRequest` berisi `documentNumber`, `basedOnVersion`, `lines`, `vendorDeliveryNo` (wajib untuk RCV), dan `mode`. `submit()` atomik: stok ±, mutasi, riwayat, status dokumen, dan hapus draf berhasil semua atau tidak sama sekali. Status SUBMITTED dipakai kalau `close` atau semua sisa terpenuhi. Error: `rulesNotMet`, `documentAlreadySubmitted`, `documentChanged` (draf ikut dibuang), `DataUnavailableException` (draf tetap ada). `getHistory()` hanya transaksi SUBMITTED gudang operator, terbaru dulu. `getTransaction(number)` → `NotFoundException` untuk gudang lain. |
| `stock_card_repository.dart` | `searchItems(query)` mencocokkan kode/nama secara `contains` case-insensitive, mengembalikan barang gudang operator diurutkan per kode; query kosong = semua. `getItem(code)` mengembalikan saldo terbaru atau `NotFoundException`. `getMovements(code)` terbaru dulu, list kosong kalau belum ada mutasi. |
| `audit_repository.dart` | `recent({limit = 100})` mengembalikan jejak gudang operator, terbaru dulu. Baca saja; penulisan dilakukan trigger/RPC di database. |
| `document_claim_repository.dart` | `getClaim(number)` mengembalikan klaim masih berlaku atau `null` kalau kedaluwarsa. `claim(number)` berhasil kalau bebas, milik sendiri, atau sudah kedaluwarsa; gagal kalau dipegang operator lain. `release(number)` tidak gagal kalau bukan milik pemanggil. `activeClaims()` menandai kartu yang sedang dikerjakan orang lain. Klaim **bukan** pengganti validasi `version` saat submit. |
| `session_device_repository.dart` | Satu NIK hanya aktif di satu perangkat. `activeDevice(nik)` mengembalikan `null` hanya kalau tidak ada sesi; query gagal → `DataUnavailableException`. `register(nik, deviceId, {force = false})` mengembalikan `false` kalau dipegang perangkat lain dan `force = false`, `unregister(...)` memanggil RPC `end_session` dan tidak gagal kalau sesi sudah hilang. |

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
- Aksi audit yang ditulis server: `login` dan `force_session` (RPC
  `start_session`), `logout` (RPC `end_session`, hanya kalau ada baris sesi
  yang benar-benar dilepas), `claim`, `release`, `submit`, `delete_draft`,
  `archive`, dan `restore`.
- **Jangan** menulis `audit_events` dari Edge Function: permintaan PostgREST
  dari fungsi berjalan sebagai `authenticated`, bukan `service_role`, sehingga
  ditolak RLS. Semua penulisan audit lewat RPC `security definer`.
- Arsip ditolak untuk dokumen `SUBMITTED` (`ALREADY_SUBMITTED`) dan dokumen
  yang sedang dipegang operator lain (`DOCUMENT_CLAIMED`). Trigger
  `reference_documents_guard_archived` juga menolak dokumen arsip berubah
  menjadi `SUBMITTED` (`DOCUMENT_ARCHIVED`).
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

## 5. Draf dan arsip (keputusan 2026-12-12)

Draf transaksi **tidak lagi** disimpan di perangkat. Keputusan kelompok: draf
dan arsip disimpan di Supabase, karena syarat matkul meminta operasi hapus
yang benar-benar terjadi pada database, sedangkan draf di memori hilang
setiap aplikasi ditutup.

| Hal | Tempat | Penulisan |
| :--- | :--- | :--- |
| Draf transaksi | `transaction_drafts` + `transaction_draft_items` | RPC `save_draft`, `delete_draft` |
| Arsip dokumen | `reference_documents.archived_at` dan `archived_by` | RPC `archive_document`, `restore_document` |

- RLS kedua tabel draf hanya memberi `select` untuk baris milik sendiri
  (`operator_id = auth.uid()`). Tidak ada policy insert/update/delete, jadi
  satu-satunya jalur tulis adalah RPC `security definer`.
- `delete_draft` adalah DELETE sungguhan dan menulis audit `delete_draft`,
  karena satu-satunya jejak draf yang hilang justru harus tercatat.
- Arsip adalah soft delete: dokumen hilang dari daftar kerja tetapi barisnya
  utuh, transaksinya tidak berubah, dan **Pulihkan** mengembalikannya.
- `save_draft` menolak barang di luar dokumen, kuantitas negatif, dan dokumen
  yang sudah diarsipkan. Submit pada dokumen arsip ditolak
  (`DOCUMENT_ARCHIVED`) oleh trigger `reference_documents_guard_archived`.
- Mode tiruan meniru semuanya di memori (`MockDraftRepository`,
  `MockReferenceDocumentRepository`), termasuk audit `delete_draft`, `archive`,
  dan `restore`.
- Yang tetap tidak bisa dihapus: transaksi yang sudah disubmit, mutasi stok,
  dokumen referensi, dan `audit_events`.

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
| `0007_profiles_read_warehouse.sql` | Policy `profiles_read_warehouse`: operator boleh membaca profil rekan **satu gudang**, supaya nama dan NIK pemroses tampil di riwayat, kartu stok, dan klaim dokumen. Profil gudang lain tetap tertutup. |
| `0008_demo_stock_limit.sql` | Satu dokumen tambahan `BON-2611-0018` untuk mendemokan batas stok INT: `BRG-0007` diminta 30 TBG sedangkan saldo 24 TBG. |
| `0009_drafts.sql` | Tabel `transaction_drafts` dan `transaction_draft_items`, RLS baca-sendiri, RPC `save_draft` dan `delete_draft`. (Di repo asal bernomor `0007_drafts`.) |
| `0010_archive.sql` | Kolom `archived_at` dan `archived_by` pada `reference_documents`, indeks `(warehouse_code, type, archived_at)`, RPC `archive_document` dan `restore_document`. (Di repo asal `0008_archive`.) |
| `0011_draft_guards.sql` | Trigger `reference_documents_guard_archived` dan pengetatan `save_draft`. (Di repo asal `0009_draft_guards`.) |
| `0012_session_audit.sql` | RPC `end_session(p_device_id)` yang melepas sesi perangkat pemanggil dan menulis audit `logout`. (Di repo asal `0010_session_audit`.) |
| `0013_session_audit_fix.sql` | Memindahkan audit `login` ke `start_session` dan `logout` ke `end_session`; Edge Function tidak lagi menulis audit. (Di repo asal `0011_session_audit_fix`.) |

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

- `save_draft(p_document_number, p_based_on_version, p_lines)`: menolak
  dokumen yang tidak ada/diarsipkan (`NOT_FOUND`), barang di luar dokumen, dan
  kuantitas negatif (`RULES_NOT_MET: ...`); menimpa draf lama milik operator.
- `delete_draft(p_document_number)`: menghapus draf milik pemanggil dan
  menulis audit `delete_draft` hanya kalau ada baris terhapus.
- `archive_document(p_document_number)` / `restore_document(...)`: mengisi atau
  mengosongkan `archived_at` dan `archived_by`; menolak `SUBMITTED`
  (`ALREADY_SUBMITTED`) dan dokumen yang dipegang operator lain
  (`DOCUMENT_CLAIMED`); menulis audit `archive`/`restore`.
- `end_session(p_device_id)`: melepas baris `active_sessions` milik perangkat
  pemanggil dan menulis audit `logout` hanya kalau ada baris terhapus.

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
| `supabase_reference_document_repository.dart` | Select dokumen + item + `items`, urut `document_date` desc, tanpa dokumen ber-`archived_at`; `_withStock` mengisi `availableStock` INT dari `stocks.quantity`. Arsip/pulihkan lewat RPC. Tidak ada filter gudang di klien karena RLS. |
| `supabase_draft_repository.dart` | Baca `transaction_drafts` + embed `transaction_draft_items` (RLS membatasi ke draf sendiri); tulis lewat RPC `save_draft`, hapus lewat `delete_draft`. |
| `supabase_transaction_repository.dart` | Memanggil RPC `submit_transaction` lalu `getTransaction(number)`. |
| `supabase_stock_card_repository.dart` | Kartu stok dari `items` + `stocks`; mutasi dari `transaction_items` join `transactions` + `profiles`, hanya `quantity > 0`; saldo setelah mutasi dihitung mundur. |
| `supabase_audit_repository.dart` | Baca `audit_events`, urut `at` desc, dibatasi `limit`. |
| `supabase_document_claim_repository.dart` | Baca `document_claims`; klaim/release via RPC; `activeClaims()` menyaring `expires_at > now()`. |
| `supabase_session_device_repository.dart` | Baca `active_sessions`; daftar via RPC `start_session`; `unregister` memanggil RPC `end_session` **sebelum** `signOut`, karena RPC membaca identitas dari JWT. |

Sudah diverifikasi ke project Supabase `btbwmdzffjquhfgvuesb` (region
Singapore) pada 2026-12-12: login lewat Edge Function versi 4, RLS membatasi
data per gudang, RPC draf/arsip/audit berjalan dengan `role authenticated`,
dan alur layar ditelusuri di browser. Yang belum diuji: perangkat Android
fisik.

## 7. Daftar layar dan data untuk tangkapan layar laporan §2.6

Tabel 2.1 ada di PDF hlm. 9–10 (bagian 2.4). Bagian §2.6 **tidak kosong**:
hlm. 11 berisi 1 gambar Login; hlm. 12 berisi 6 gambar Dokumen/Ringkasan/
Konfirmasi; hlm. 13 berisi 3 gambar Kartu Stok dan 2 gambar Riwayat. Bagian
§2.6.5 Profil hanya berjudul, tanpa gambar. Catatan lama di `PROGRESS.md`
bahwa §2.6 kosong sudah basi terhadap PDF saat ini.

### 13 layar Tabel 2.1 dan route di kode

| No. | Layar | Route / kelas | Berkas |
| :--- | :--- | :--- | :--- |
| 1 | Splash Screen | `/`, `SplashScreen` | `lib/screens/splash_screen.dart` |
| 2 | Login Screen | `/login`, `LoginScreen` | `lib/screens/login_screen.dart` |
| 3 | Halaman Utama | `/beranda`, `HomeShell` (empat tab) | `lib/screens/home_shell.dart` |
| 4 | Daftar Dokumen Referensi | tab ke-0, `DocumentListScreen` | `lib/screens/documents/document_list_screen.dart` |
| 5 | Detail Transaksi | `/dokumen/detail`, arg `documentNumber` | `lib/screens/documents/transaction_detail_screen.dart` |
| 6 | Ringkasan Transaksi | `/dokumen/ringkasan`, arg `TransactionViewModel` | `lib/screens/documents/transaction_summary_screen.dart` |
| 7 | Konfirmasi Submit | dialog `AlertDialog` di Ringkasan, bukan route | `lib/screens/documents/transaction_summary_screen.dart` |
| 8 | Daftar Kartu Stok | tab ke-1, `StockCardListScreen` | `lib/screens/stock/stock_card_list_screen.dart` |
| 9 | Detail Kartu Stok | `/kartu-stok/detail`, arg `itemCode` | `lib/screens/stock/stock_card_detail_screen.dart` |
| 10 | Label QR Code | `/kartu-stok/label-qr`, arg `itemCode` | `lib/screens/stock/qr_label_screen.dart` |
| 11 | Riwayat Transaksi | tab ke-2, `HistoryListScreen` | `lib/screens/history/history_list_screen.dart` |
| 12 | Detail Riwayat | `/riwayat/detail`, arg `transactionNumber` | `lib/screens/history/history_detail_screen.dart` |
| 13 | Profil | tab ke-3, `ProfileScreen` | `lib/screens/profile/profile_screen.dart` |

Definisi route ada di `lib/screens/app_routes.dart:24-34`. Dua layar di luar
Tabel 2.1 tidak punya tangkapan di §2.6: `ScannerScreen` (`/dokumen/scan`) dan
`ActivityScreen` (`/profil/aktivitas`).

### Kondisi data per tangkapan

Semua tangkapan memakai backend tiruan bawaan. Akun utama Budi Santoso
(`210457`, WH01, sandi `stockisi123`); operator lain Rina `210512`, akun
nonaktif Agus `198803`, dan Siti `220118` dari WH02. Seed sudah memutar 9
submit historis, sehingga saldo dan riwayat terisi sebelum app dibuka. Draf
Budi: `BON-2611-0014` (masih valid) dan `PO-2611-0043` (basi). PDF memakai
tanggal perangkat 23 Nov 2026 dan nomor submit pertama
`TRX-RCV-261123-0010`; bila dijalankan hari ini, nomornya mengikuti tanggal
perangkat, misalnya `TRX-RCV-261129-0010`.

| No. | Layar | Bukti di PDF | Kondisi data |
| :--- | :--- | :--- | :--- |
| 2 | Login | hlm. 11, §2.6.1 | Sesi kosong, form kosong, NIK difokus. Cabang: `198803` → "Akun Anda nonaktif...", sandi salah → "NIK atau kata sandi salah.", `STOCKISI_MOCK_FAIL=login` → banner koneksi, NIK terdaftar di perangkat lain → "Akun sedang dipakai". |
| 3 | Halaman Utama | tanpa gambar | Empat tab: Dokumen, Kartu Stok, Riwayat, Profil; header memuat `WH01 · Budi`. |
| 4 | Daftar Dokumen | hlm. 12, gambar 1–2 | Sebelum submit: RCV OPEN `PO-2611-0048` (3 item), `PO-2611-0046` (3), `PO-2611-0041` (4), dan `PO-2611-0043` (5 item, "3 dari 5 item terpenuhi", "Ada draf"). Setelah submit `PO-2611-0048`, ambil tangkapan grup "Selesai" yang berisi dokumen itu bersama `PO-2610-0038`, `PO-2610-0034`, dan `PO-2610-0031`. |
| 5 | Detail Transaksi | hlm. 12, gambar 3 | Buka `PO-2611-0048` saat OPEN dan belum ada input: 3 item Belum, target `BRG-0004` 12 PAIL, `BRG-0005` 20 KLG, `BRG-0015` 80 SAK. Untuk draf, buka `PO-2611-0043`. |
| 6 | Ringkasan | hlm. 12, gambar 5–6 | Gambar 5: semua Pending, surat jalan kosong, rekap `0/12 PAIL`, `0/20 KLG`, `0/80 SAK`. Gambar 6: setelah submit dengan "Tandai Selesai", dialog sukses berisi nomor transaksi dan tombol "Kembali ke daftar dokumen". |
| 7 | Konfirmasi Submit | hlm. 12, gambar 4 | Ketiga item sudah Parsial atau "Tidak tersedia", surat jalan terisi, tombol Submit ditekan → dialog "Ada 3 item Parsial" dengan Batal / Tandai Selesai / Simpan sebagai Partial. |
| 8 | Daftar Kartu Stok | hlm. 13, gambar 1 | Pencarian kosong; lima baris pertama `BRG-0001` 80 LBR, `BRG-0002` 900 PCS, `BRG-0003` 900 PCS, `BRG-0004` 14 PAIL, `BRG-0005` 24 KLG. Angka `BRG-0004/0005/0015` berubah setelah submit `PO-2611-0048`. |
| 9 | Detail Kartu Stok | hlm. 13, gambar 2 | Buka `BRG-0001`: 80 LBR, rak A-01-01, dua mutasi — RCV `PO-2610-0031` / `TRX-RCV-261007-0001` +120 (NIK `210457`) dan INT `BON-2610-0019` / `TRX-INT-261028-0004` −40 (NIK `210512`). |
| 10 | Label QR | hlm. 13, gambar 3 | Buka `BRG-0005`: Thinner Epoxy 5 L, payload `BRG-0005|KLG|WH01`, satuan KLG, WH01, rak C-01-03, catatan tanpa pencetakan. |
| 11 | Riwayat | hlm. 13, gambar 4 | `TRX-INT-261119-0009` / `BON-2611-0012` (Rina, masih terbuka), `TRX-RCV-261118-0008` / `PO-2611-0043`, `TRX-INT-261110-0006` / `BON-2611-0006`, `TRX-INT-261028-0004` / `BON-2610-0019`, `TRX-RCV-261021-0003` / `PO-2610-0038`. Transaksi WH02 tidak tampil. |
| 12 | Detail Riwayat | hlm. 13, gambar 5 | Buka `TRX-INT-261119-0009`: Intransit, `BON-2611-0012`, 19 Nov 2026 15.45, Rina Wulandari (`210512`), WH01, penanda "Dokumen masih terbuka", item `BRG-0012` 12 PCS, `BRG-0002` 500 PCS, `BRG-0003` 500 PCS, `BRG-0008` 60 PCS. |
| 13 | Profil | hlm. 13, §2.6.5 judul saja | Profil Budi: NIK `210457`, `WH01 · Gudang Bahan Baku Sidoarjo`, peran Operator gudang, tautan Aktivitas, tombol Logout. Untuk melengkapi, logout dengan draf → dialog berisi `BON-2611-0014` dan `PO-2611-0043`. |

Tangkapan di PDF diambil sebelum perapian 2026-11-24, jadi ada perbedaan
dengan kode sekarang: daftar dokumen memakai grup "Perlu diproses"/"Selesai",
bukan chip Terbuka/Selesai/Semua; riwayat dikelompokkan per bulan; label status
memakai Belum/Parsial/Selesai; dan membuka Detail Transaksi kini meminta klaim
5 menit. Pastikan tidak ada klaim aktif dari operator lain saat mengambil
tangkapan ulang.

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
