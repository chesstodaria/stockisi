# Kondisi Data untuk Tangkapan Layar

Dipakai kalau tangkapan layar laporan perlu diperbarui atau diambil ulang.
Laporan versi 2026-11-29 sudah memuat bagian 2.6 dengan tangkapan layar per
layar; daftar ini memastikan kondisi datanya bisa diulang persis.

Ambil dengan jendela selebar **390 x 844** (mode HP DevTools), login sebagai
**Budi Santoso (`210457`, sandi `stockisi123`)**,
kecuali disebut lain.

Supaya hasilnya bisa diulang, pakai mode tiruan:

```powershell
flutter run -d chrome --dart-define=STOCKISI_USE_SUPABASE=false
```

Sebutkan di laporan bahwa data pada tangkapan layar adalah data demo.

| # | Layar | Yang harus tampil | Cara menyiapkan |
| :--- | :--- | :--- | :--- |
| 1 | Login | Form kosong, wordmark Stockisi, tombol Masuk | Buka app, jangan login. Untuk varian gagal: isi NIK `198803` + sandi `stockisi123`, ambil setelah banner "Akun Anda nonaktif" muncul |
| 2 | Daftar Dokumen | Segmen RCV aktif, kartu `PO-2611-0043` dengan progres Partial dan penanda "Ada draf", satu kartu Selesai redup | Login Budi, tab Dokumen, filter Terbuka. Untuk penanda draf: buka `PO-2611-0043`, input satu item, kembali → Simpan draf |
| 3 | Detail Transaksi | Header progres "x dari y item diperiksa", kartu item dengan Target/Diinput, tombol Scan QR | Dari daftar, buka `PO-2611-0048`. Ambil sebelum menginput apa pun |
| 4 | Scan QR | Layar kamera dengan kotak bidik dan tombol senter | Tekan Scan QR. Di browser tanpa izin kamera, ambil layar penolakan izin + tombol Input manual sebagai gantinya |
| 5 | Input manual | Kolom kode barang, jumlah, nama barang yang cocok, tombol simpan | Dari Detail `PO-2611-0048` → Input manual → ketik `BRG-0004`, jumlah `12` |
| 6 | Ringkasan Transaksi | Rekap item, hitungan status, kolom nomor surat jalan (RCV), tombol Submit | Dari Detail, isi semua item `PO-2611-0048` lalu Ringkasan. Untuk varian Partial: buka `PO-2611-0043`, isi sisa BRG-0012 24 dan BRG-0015 60 |
| 7 | Konfirmasi Submit | Dialog "Submit transaksi?" atau "Ada n item Partial" dengan tiga tombol | Tekan Submit di Ringkasan. Ambil versi Partial dari `PO-2611-0043` |
| 8 | Kartu Stok | Kolom pencarian di atas, daftar barang dengan rak dan saldo | Tab Kartu Stok, kata kunci kosong |
| 9 | Detail Kartu Stok | Nama, kode, rak, gudang, saldo besar, tombol Label QR, riwayat mutasi | Ketuk `BRG-0004` atau barang yang baru diterima saat demo |
| 10 | Label QR | QR besar dan isi `kode|satuan|gudang` di bawahnya | Dari Detail Kartu Stok → Label QR. Contoh isi: `BRG-0004|PAIL|WH01` |
| 11 | Riwayat | Daftar transaksi SUBMITTED, dikelompokkan per bulan, badge RCV/INT | Tab Riwayat |
| 12 | Detail Riwayat | Header transaksi (nomor, dokumen, waktu, operator, surat jalan) dan tabel item | Ketuk transaksi teratas di Riwayat |
| 13 | Profil | Avatar inisial, nama, NIK, gudang, tombol Aktivitas, Logout | Tab Profil |

Variasi tambahan yang berguna untuk laporan:

| Kondisi | Cara |
| :--- | :--- |
| Akun nonaktif | Login `198803` |
| Data gudang lain | Login `220118`, tab Dokumen dan Kartu Stok hanya berisi WH02 |
| Batas stok INT | Buka `BON-2611-0016`, input argon melebihi saldo |
| Dialog logout dengan draf | Simpan draf, lalu tab Profil → Logout |
| Aktivitas | Profil → Aktivitas (jejak masuk, klaim, submit) |
| Konfirmasi berhasil | Submit `PO-2611-0048` sampai dialog nomor transaksi muncul |

Catatan pengambilan:

- Pastikan status bar jam dan baterai konsisten; emulasi HP di DevTools tidak
  menampilkan keduanya, jadi laporan cukup menyebut ukuran viewport.
- Jangan memotong dialog; ambil seluruh layar termasuk latar redup.
- Simpan berkas dengan nomor layar, misalnya `06-ringkasan-transaksi.png`,
  supaya mudah disusun ulang di laporan.
