# Serah Terima Layer Data

Dokumen ini untuk anggota kelompok yang meneruskan atau merawat layer data
Stockisi. Semua yang tertulis di sini sudah terpasang di project Supabase
`btbwmdzffjquhfgvuesb` (region Singapore) dan dipakai sebagai bawaan aplikasi
(`STOCKISI_USE_SUPABASE=true`).

Yang **tidak** perlu dibaca lagi: kode layar di `lib/screens/` dan
`lib/viewmodels/`. Semua yang dibutuhkan untuk mengubah backend ada di dokumen
ini.

---

## 1. Titik sambung

| Hal | Lokasi |
| :--- | :--- |
| Pemilihan sumber data | `lib/main.dart` (satu-satunya tempat) |
| URL dan anon key | `lib/config/supabase_config.dart` |
| Kontrak repository | `lib/data/repositories/` |
| Implementasi Supabase | `lib/data/supabase/` |
| Draf lokal | `lib/data/local/local_draft_repository.dart` |
| Skema, RLS, RPC | `supabase/migrations/` |
| Login NIK | `supabase/functions/login/index.ts` |

Anon key boleh ada di repo: yang membatasi akses adalah RLS. **Service role
key tidak boleh** masuk repo, APK, atau web. Service role hanya dipakai di
Edge Function, dari environment Supabase.

Flag runtime:

```powershell
flutter run -d chrome                                   # Supabase (bawaan)
flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=false  # data tiruan
```

Bila URL atau key perlu diganti tanpa menyentuh kode:

```powershell
flutter run -d chrome `
  --dart-define=STOCKISI_SUPABASE_URL=https://<ref>.supabase.co `
  --dart-define=STOCKISI_SUPABASE_ANON_KEY=<anon-key>
```

## 2. Isi project Supabase

Urutan migrasi **wajib** dijalankan berurutan:

| Berkas | Isi |
| :--- | :--- |
| `0001_schema.sql` | 8 tabel laporan 2.7 + 3 tabel operasional, enum, sequence nomor transaksi |
| `0002_rls.sql` | RLS semua tabel, hanya SELECT untuk `authenticated` |
| `0003_private_helpers.sql` | `private.current_profile()` dan `private.current_warehouse()` |
| `0004_rpc.sql` | `claim_document`, `release_document`, `start_session`, `submit_transaction` |
| `0005_seed_accounts.sql` | Dua gudang, empat akun demo, baris `auth.users` + `auth.identities` |
| `0006_seed_data.sql` | 19 barang, saldo, 12 dokumen referensi, 44 item dokumen |
| `0007_profiles_read_warehouse.sql` | Profil rekan satu gudang bisa dibaca (nama/NIK pemroses di riwayat) |

Edge Function `login` dideploy dengan `verify_jwt = false`, karena fungsinya
justru menukar NIK + kata sandi menjadi sesi. Isinya memakai
`SUPABASE_SERVICE_ROLE_KEY` dari environment dan memetakan NIK ke email
internal `nik@stockisi.local`.

Cara menerapkan ulang dari nol:

```powershell
supabase link --project-ref btbwmdzffjquhfgvuesb
supabase db push
supabase functions deploy login --no-verify-jwt
```

Tanpa Supabase CLI, seluruh isi `supabase/migrations/*.sql` boleh ditempel ke
SQL Editor dengan urutan yang sama, lalu `index.ts` ditempel ke Edge Function
`login`. Catatan di `0005_seed_accounts.sql` menjelaskan kolom `auth.users`
yang wajib berisi string kosong (bukan NULL) dan `email_confirmed_at` yang
wajib terisi; tanpa itu login GoTrue gagal dengan 500.

### Akun demo

Kata sandi semua akun: `stockisi123`.

| NIK | Nama | Gudang | Status |
| :--- | :--- | :--- | :--- |
| `210457` | Budi Santoso | WH01 | aktif |
| `210512` | Rina Wulandari | WH01 | aktif (operator lain) |
| `220118` | Siti Rahmawati | WH02 | aktif |
| `198803` | Agus Prasetyo | WH01 | nonaktif |

## 3. Kontrak repository

Layar hanya mengenal kontrak ini. Implementasi Supabase bekerja atas nama
operator yang login; **layar tidak pernah mengirim kode gudang**, dan RLS
melengkapinya.

| Kontrak | Janji ke layar |
| :--- | :--- |
| `AuthRepository` | `login(nik, sandi)` mengembalikan profil atau melempar `invalidCredentials` (NIK salah dan sandi salah memakai pesan yang sama) / `inactiveAccount` / `DataUnavailableException`. `restoreSession()` mengembalikan profil dari sesi tersimpan, atau null. `logout()` tidak pernah gagal dari sisi layar. |
| `ReferenceDocumentRepository` | `getDocuments(type)` dan `getDocument(number)` hanya berisi dokumen gudang operator. Item membawa `orderedQuantity`, `processedQuantity` (sisa dihitung dari keduanya), dan untuk INT `availableStock`. |
| `DraftRepository` | Draf per dokumen milik operator yang login. `getDraft`, `getDocumentNumbersWithDraft`, `saveDraft`, `deleteDraft`. Draf dikembalikan apa adanya; layar yang membandingkan `basedOnVersion`. |
| `TransactionRepository` | `submit(request)` atomik: satu panggilan RPC. `getHistory()` hanya transaksi gudang operator, terbaru dulu. `getTransaction(number)` melempar `NotFoundException` untuk gudang lain. |
| `StockCardRepository` | `searchItems(query)` mencari kode/nama, tidak peka huruf. `getItem` melempar `NotFoundException`. `getMovements` terbaru dulu dan membawa NIK operator. |
| `AuditRepository` | `recent()` hanya baca, jejak gudang operator. |
| `DocumentClaimRepository` | Klaim sementara per dokumen; klaim kedaluwarsa dianggap bebas. Bukan pengganti cek `version` saat submit. |
| `SessionDeviceRepository` | Satu NIK satu perangkat. `register(force: false)` mengembalikan false bila dipegang perangkat lain. |

Pemetaan kegagalan untuk `TransactionRepository.submit`:

| Pesan RPC | Exception di app | Akibat di layar |
| :--- | :--- | :--- |
| `NOT_SIGNED_IN` | `NotSignedInException` | Sesi berakhir, kembali ke login |
| `NOT_FOUND` | `NotFoundException` | Dokumen bukan milik gudang operator |
| `ALREADY_SUBMITTED` | `SubmitException(documentAlreadySubmitted)` | Dialog "sudah diproses operator lain" |
| `DOCUMENT_CHANGED` | `SubmitException(documentChanged)` | Dialog yang sama, draf dibuang |
| `RULES_NOT_MET: ...` | `SubmitException(rulesNotMet, serverMessage)` | Pesan aturan bisnis apa adanya |
| lainnya | `DataUnavailableException` | Banner koneksi, input tetap ada |

## 4. Aturan bisnis: klien dan server

Yang di klien **bukan** pengaman; server yang menegakkan. Keduanya harus tetap
sama.

- Kuantitas > 0, tidak melebihi sisa (`ordered - processed`), dan untuk INT
  tidak melebihi `stocks.quantity`.
- Item ditandai "Tidak tersedia": kuantitas 0, `marked_unavailable = true`,
  tidak mengubah stok. Bisa dibatalkan (kembali Pending).
- Submit ditolak selama ada item yang belum diperiksa (sisa > 0 dan tidak ada
  baris input).
- RCV wajib `vendor_delivery_no`.
- `mode = close` atau seluruh sisa terpenuhi → dokumen SUBMITTED. Selain itu
  dokumen tetap OPEN dan `processed_quantity` bertambah.
- Submit menaikkan `reference_documents.version`, menulis `transactions` +
  `transaction_items`, menambah/mengurangi `stocks`, menghapus klaim dokumen,
  dan menulis `audit_events`.
- Nomor transaksi: `TRX-{RCV|INT}-{YYMMDD}-{sequence 4 digit}` dari
  `transaction_number_seq`. Sequence global, bukan per tanggal.

Semua penulisan lewat RPC `SECURITY DEFINER`; tabel publik hanya punya policy
SELECT. Karena itu advisor Supabase memunculkan peringatan
`authenticated_security_definer_function_executable` untuk keempat RPC — itu
memang disengaja.

## 5. Pemetaan model ke tabel

| Model Dart | Tabel | Catatan |
| :--- | :--- | :--- |
| `OperatorProfile` | `profiles` + `warehouses` | `id` = `auth.users.id`, NIK identitas bisnis |
| `ReferenceDocument` | `reference_documents` | `version` tidak ada di laporan 2.7; ditambahkan untuk mendeteksi perubahan |
| `ReferenceDocumentItem` | `reference_document_items` + `items` | `processedQuantity` = kolom `processed_quantity`; sisa dihitung app |
| `StockItem` | `items` + `stocks` | Saldo dari `stocks.quantity` |
| `StockMovement` | `transaction_items` + `transactions` + `profiles` | Saldo setelah mutasi dihitung mundur dari saldo terkini |
| `TransactionRecord` | `transactions` + `transaction_items` + `profiles` | `closedDocument` = kolom `closed_document` |
| `Draft` | Tidak ada tabel | Disimpan di perangkat (lihat bagian 7) |
| `AuditEvent` | `audit_events` | Hanya baca dari app |
| `DocumentClaim` | `document_claims` | Klaim 5 menit, diperbarui saat dokumen dibuka |

Tiga tabel operasional (`audit_events`, `document_claims`, `active_sessions`)
tidak ada di laporan 2.7 dan tidak masuk hitungan delapan tabel utama.

## 6. RLS dan data yang terlihat

- Semua tabel: hanya SELECT untuk `authenticated`; tidak ada INSERT/UPDATE/DELETE.
- Semua policy dibatasi `warehouse_code = private.current_warehouse()`.
- `profiles_read_own` tetap ada; `profiles_read_warehouse` (0007) menambah
  akses ke rekan satu gudang, supaya join `profiles` di riwayat, kartu stok,
  dan klaim mengembalikan nama/NIK pemroses. Tanpa policy ini, transaksi
  operator lain tampil tanpa nama.
- `active_sessions` hanya baris sendiri.

## 7. Draf

Sesuai teks laporan, draf disimpan **di perangkat**, bukan di Supabase:
`LocalDraftRepository` memakai `flutter_secure_storage`, dipisah per NIK, dan
tetap ada setelah app ditutup atau halaman web dimuat ulang. Isi draf adalah
`basedOnVersion`, daftar baris (`quantity`, `markedUnavailable`), dan waktu
simpan.

Kalau kelompok memutuskan draf pindah ke Supabase (misalnya sebagai transaksi
`DRAFT`), cukup ganti implementasi `DraftRepository` dan pembuatannya di
`main.dart`; layar tidak perlu diubah. Keputusan itu belum diambil.

## 8. Batas yang masih ada

- Sesi perangkat hanya mendaftarkan perangkat aktif; tidak ada pemutusan paksa
  dari server. `unregister` tidak melakukan apa pun karena `signOut` sudah
  menghapus sesi Auth.
- Klaim dokumen 5 menit hanya mengurangi tabrakan, bukan mengunci permanen;
  submit tetap memeriksa `version`.
- Belum ada trigger yang menolak `stocks.quantity < 0` selain check constraint
  dan validasi RPC.
- Riwayat audit tidak punya pembersihan/retensi.
- Uji otomatis (135 test) memakai repository tiruan. Tidak ada test integrasi
  yang memanggil Supabase, supaya CI tidak butuh kredensial dan jaringan.
  Perubahan RPC/RLS harus diuji manual (langkah di `docs/DEMO.md`).

## 9. Daftar periksa setelah mengubah backend

1. `flutter analyze` → `No issues found!`
2. `flutter test` → 139 test lulus (termasuk 4 test draf lokal).
3. Jalankan dengan Supabase, login `210457` / `stockisi123`.
4. Buka satu RCV, submit lengkap, lalu cek:
   - saldo barang berubah di tab Kartu Stok,
   - mutasi baru muncul dengan NIK operator,
   - transaksi muncul di Riwayat dengan item yang sama,
   - dokumen hilang dari daftar Terbuka.
5. Submit INT dengan kuantitas di atas saldo → ditolak dengan pesan batas.
6. Login `198803` → pesan akun nonaktif.
7. Login `220118` → hanya melihat data WH02.
