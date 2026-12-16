# Pembagian Berkas per Anggota

Dokumen ini dipakai untuk memindahkan sisa pekerjaan dari **repo lama
(`Stockish`)** ke **repo ini (`stockisi`)**. Tiap orang menyalin berkasnya
sendiri, lalu commit dengan akun GitHub masing-masing.

## Aturan main

1. **Satu berkas, satu pemilik.** Hanya salin berkas di daftar namamu. Jangan
   menyentuh berkas orang lain.
2. **Jangan pernah `git add .` atau `git add -A`.** Selalu `git add` dengan
   daftar berkas milikmu. Repo ini dikerjakan tujuh orang sekaligus.
3. **Timpa berkas yang sudah ada.** Sebagian berkas sudah ada di repo ini dalam
   versi lama; yang benar adalah versi dari repo lama.
4. **Jangan memperbaiki error dengan mengubah berkas orang lain.** Kalau
   `flutter analyze` masih error setelah kamu commit, itu normal: berkas anggota
   lain belum masuk.
5. Semua path di bawah **relatif terhadap root masing-masing repo**. Di repo
   lama, berkas `lib/` dan `test/` berada di dalam folder `stockisi/`.

## Langkah untuk semua orang

### 1. Sekali saja: atur identitas

```powershell
git config user.name "Nama Lengkap"
git config user.email "email-github@contoh.com"
```

Pakai email yang sama dengan akun GitHub, supaya commit-nya terhubung ke
profilmu.

### 2. Ambil versi terbaru

```powershell
git pull --rebase
```

### 3. Siapkan skrip salin

Buka PowerShell di **root repo ini** (folder yang berisi `pubspec.yaml`), lalu
jalankan blok ini sekali. Ganti dua path di bawah dengan lokasi di komputermu.

```powershell
# Root repo lama (folder yang berisi AGENTS.md, docs/, dan stockisi/)
$asal   = "D:\path\ke\Stockish"

# Root repo ini (folder yang berisi pubspec.yaml)
$tujuan = "D:\path\ke\stockisi"

function Salin-Bagian {
  param([string[]]$daftar)
  foreach ($p in $daftar) {
    $sumber = if ($p -like "lib/*" -or $p -like "test/*") {
      Join-Path $asal "stockisi/$p"
    } else {
      Join-Path $asal $p
    }
    if (-not (Test-Path $sumber)) { throw "Tidak ditemukan: $sumber" }
    $dest = Join-Path $tujuan $p
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    Copy-Item $sumber $dest -Force
    Write-Host "ok  $p"
  }
}
```

Kalau ada baris `Tidak ditemukan`, **berhenti** dan tanya Iqbal. Jangan
mengarang berkas pengganti.

### 4. Salin dan commit bagianmu

Ambil blok milikmu di bawah. Jalankan `Salin-Bagian`, cek `git status`, lalu
`git add` dan commit.

```powershell
Salin-Bagian -daftar $daftar
git status --short     # harus hanya berkas milikmu
git add $daftar
git commit -m "pesan commit"
```

Kalau `git status` menampilkan berkas di luar daftarmu, **jangan commit** —
bertanya dulu.

### 5. Kirim

```powershell
git pull --rebase
git push
```

Kalau ditolak karena sudah ada yang push duluan, ulangi `git pull --rebase`
lalu `git push` lagi.

---

## Ringkasan

| Anggota | Jumlah commit | Bagian |
| :--- | ---: | :--- |
| Iqbal | 2 | Integrasi Supabase, perapian aset, kartu stok & riwayat |
| Aurelyo | 1 | Backend Supabase: skema, RLS, RPC, Edge Function, repository klien |
| Faiz | 2 | Model & kontrak data; dokumen proyek dan laporan |
| Fasa | 1 | Fondasi desain, komponen bersama, shell aplikasi |
| Waffi | 2 | Daftar dokumen & pemindai QR; detail dan ringkasan transaksi |
| Dzakwan | 2 | Sesi perangkat, konektivitas, QR; login dan profil |
| Izaaz | 2 | Komponen kartu & status; seluruh test |

---

## Aurelyo — backend Supabase

Satu commit, tapi isinya paling berat: skema database, kebijakan RLS, RPC
atomik, Edge Function, tujuh repository klien, dan draf di Supabase.

Catatan 2026-12-16: migrasi `0007`–`0013` dan `supabase_draft_repository.dart`
datang dari repo asal (`chesstodaria/Stockish`) saat sinkronisasi, jadi
riwayat commit-nya ada di sana. Berkasnya tetap dikelompokkan di sini karena
satu paket dengan backend.

```powershell
$daftar = @(
  "supabase/migrations/0001_schema.sql"
  "supabase/migrations/0002_rls.sql"
  "supabase/migrations/0003_private_helpers.sql"
  "supabase/migrations/0004_rpc.sql"
  "supabase/migrations/0005_seed_accounts.sql"
  "supabase/migrations/0006_seed_data.sql"
  "supabase/migrations/0007_profiles_read_warehouse.sql"
  "supabase/migrations/0008_demo_stock_limit.sql"
  "supabase/migrations/0009_drafts.sql"
  "supabase/migrations/0010_archive.sql"
  "supabase/migrations/0011_draft_guards.sql"
  "supabase/migrations/0012_session_audit.sql"
  "supabase/migrations/0013_session_audit_fix.sql"
  "supabase/functions/login/index.ts"
  "lib/config/supabase_config.dart"
  "lib/data/supabase/supabase_auth_repository.dart"
  "lib/data/supabase/supabase_audit_repository.dart"
  "lib/data/supabase/supabase_document_claim_repository.dart"
  "lib/data/supabase/supabase_draft_repository.dart"
  "lib/data/supabase/supabase_reference_document_repository.dart"
  "lib/data/supabase/supabase_session_device_repository.dart"
  "lib/data/supabase/supabase_stock_card_repository.dart"
  "lib/data/supabase/supabase_transaction_repository.dart"
)
```

Commit:

```text
feat(backend): skema Supabase, RLS, RPC submit, Edge Function login, dan repository klien
```

## Faiz — model & kontrak data, lalu dokumen

### Commit 1 — model dan kontrak

```powershell
$daftar = @(
  "lib/models/audit_event.dart"
  "lib/models/document_claim.dart"
  "lib/data/repositories/audit_repository.dart"
  "lib/data/repositories/document_claim_repository.dart"
  "lib/data/repositories/session_device_repository.dart"
  "lib/data/repositories/repositories.dart"
  "lib/data/mock/mock_audit_claims.dart"
  "lib/data/mock/mock_backend.dart"
  "lib/data/mock/mock_repositories.dart"
  "lib/data/repository_exceptions.dart"
  "lib/data/transaction_rules.dart"
)
```

Commit:

```text
feat(data): model dan kontrak klaim dokumen, audit, serta sesi perangkat
```

### Commit 2 — dokumen proyek

Berkas dokumen ada di root repo lama (tanpa awalan `stockisi/`): `docs/` dan
`AGENTS.md` sudah disalin Iqbal, jadi yang perlu kamu salin hanya isi `docs/`.

```powershell
$daftar = @(
  "docs/CONTEXT.md"
  "docs/PLAN.md"
  "docs/PROGRESS.md"
  "docs/DEMO.md"
  "docs/PENGEMBANGAN-UI.md"
  "docs/referensi/Laporan_Kelompok_2_Tekber_Kelas_B.pdf"
  "docs/referensi/arsip/wms-mobile-flutter-spec.md"
)
```

Setelah disalin, samakan path di dalam dokumen (dokumen lama menulis
`stockisi/lib/...`, sedangkan di repo ini `lib/...`):

```powershell
Get-ChildItem docs -Recurse -Include *.md | ForEach-Object {
  $isi = Get-Content $_.FullName -Raw
  $isi = $isi -replace 'stockisi/lib/', 'lib/' -replace 'stockisi/test/', 'test/'
  Set-Content $_.FullName $isi -NoNewline
}
```

Commit:

```text
docs: dokumen proyek dan laporan kelompok
```

## Fasa — fondasi desain dan shell

```powershell
$daftar = @(
  "lib/theme/motion.dart"
  "lib/theme/app_colors.dart"
  "lib/theme/app_dimens.dart"
  "lib/theme/app_text_styles.dart"
  "lib/theme/app_theme.dart"
  "lib/widgets/app_field.dart"
  "lib/widgets/app_header.dart"
  "lib/widgets/app_pill.dart"
  "lib/widgets/app_search_field.dart"
  "lib/widgets/app_segmented.dart"
  "lib/widgets/grouped_list.dart"
  "lib/widgets/pressable.dart"
  "lib/widgets/section_header.dart"
  "lib/widgets/status_chip.dart"
  "lib/widgets/type_pill.dart"
  "lib/screens/app_routes.dart"
  "lib/screens/home_shell.dart"
  "lib/services/formatters.dart"
)
```

Commit:

```text
feat(ui): fondasi desain, komponen bersama, dan shell aplikasi
```

> `web/manifest.json` **tidak perlu disalin.** Versi di repo ini sudah yang
> terbaru (navy `#1E2A5E`); versi di repo lama masih biru bawaan Flutter.

## Waffi — dokumen dan transaksi

### Commit 1 — daftar dokumen dan pemindai

```powershell
$daftar = @(
  "lib/screens/documents/document_list_screen.dart"
  "lib/screens/documents/scanner_screen.dart"
  "lib/viewmodels/document_list_view_model.dart"
)
```

Commit:

```text
feat(dokumen): daftar dokumen dan pemindai QR
```

### Commit 2 — detail dan ringkasan transaksi

```powershell
$daftar = @(
  "lib/screens/documents/transaction_detail_screen.dart"
  "lib/screens/documents/transaction_summary_screen.dart"
  "lib/widgets/transaction_item_card.dart"
)
```

Commit:

```text
feat(transaksi): detail dan ringkasan transaksi
```

## Dzakwan — sesi dan akun

### Commit 1 — sesi perangkat dan konektivitas

```powershell
$daftar = @(
  "lib/services/connectivity_status.dart"
  "lib/services/device_id_store.dart"
  "lib/services/qr_payload.dart"
  "lib/services/scan_launcher.dart"
  "lib/widgets/connectivity_banner.dart"
  "lib/screens/profile/activity_screen.dart"
)
```

Commit:

```text
feat(sesi): sesi perangkat, konektivitas, dan payload QR
```

### Commit 2 — login dan profil

```powershell
$daftar = @(
  "lib/screens/login_screen.dart"
  "lib/screens/profile/profile_screen.dart"
)
```

Commit:

```text
feat(akun): login dan profil
```

## Izaaz — komponen kartu dan test

### Commit 1 — komponen kartu dan status

```powershell
$daftar = @(
  "lib/widgets/document_card.dart"
  "lib/widgets/item_status_chip.dart"
  "lib/widgets/document_type_badge.dart"
  "lib/widgets/inline_error_banner.dart"
  "lib/widgets/state_views.dart"
  "lib/widgets/primary_action_button.dart"
  "lib/widgets/stockisi_wordmark.dart"
)
```

Commit:

```text
feat(ui): komponen kartu dan tampilan status
```

### Commit 2 — test

```powershell
$daftar = @(
  "test/app_navigation_test.dart"
  "test/auth_flow_test.dart"
  "test/delete_and_archive_test.dart"
  "test/document_list_test.dart"
  "test/helpers.dart"
  "test/history_and_stock_test.dart"
  "test/mock_repositories_test.dart"
  "test/mock_seed_test.dart"
  "test/scanner_screen_test.dart"
  "test/session_audit_claim_test.dart"
  "test/theme_contrast_test.dart"
  "test/transaction_detail_test.dart"
  "test/transaction_rules_test.dart"
  "test/transaction_submit_test.dart"
  "test/transaction_view_model_test.dart"
)
```

Commit:

```text
test: sesuaikan seluruh test dengan desain dan fitur baru
```

---

## Kalau ada yang tidak beres

| Gejala | Artinya | Yang dilakukan |
| :--- | :--- | :--- |
| `Tidak ditemukan: ...` saat menyalin | Path di repo lama berbeda | Berhenti, tanya Iqbal |
| `git status` menampilkan berkas orang lain | Ada yang salah salin | Jangan commit, tanya Iqbal |
| `flutter analyze` masih error setelah commit | Berkas anggota lain belum masuk | Biarkan, jangan diperbaiki dengan mengedit berkas orang lain |
| `git push` ditolak | Sudah ada yang push duluan | `git pull --rebase` lalu `git push` |
| Lupa `git config` | Commit tercatat atas nama orang lain | `git commit --amend --reset-author` sebelum push |
