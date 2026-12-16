/// Jarak, radius, dan ukuran sentuh. Semua dalam dp.
abstract final class AppSpace {
  /// Jarak antara judul dan keterangan di dalam satu baris teks.
  static const xxs = 2.0;
  static const xs = 4.0;

  /// Jarak rapat antarbaris di dalam satu kartu.
  static const tight = 6.0;
  static const sm = 8.0;

  /// Jarak antarkartu dalam satu daftar.
  static const gap = 10.0;
  static const md = 12.0;

  /// Padding di dalam kartu dan isian formulir.
  static const pad = 14.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Jarak tepi layar kiri dan kanan.
  static const screen = 16.0;

  /// Padding tegak pill berukuran normal.
  static const pill = 5.0;

  /// Padding tegak pill rapat, misalnya badge di baris keterangan.
  static const pillDense = 3.0;
}

abstract final class AppRadius {
  static const sm = 8.0;

  /// Sudut dalam thumb segmented control.
  static const segmentThumb = 7.0;

  /// Sudut trek segmented control.
  static const segment = 9.0;

  /// Sudut isian formulir.
  static const input = 10.0;
  static const md = 12.0;

  /// Sudut kartu dan baris daftar.
  static const card = 14.0;
  static const lg = 16.0;

  /// Sudut dialog dan sheet, mengikuti bahasa iOS.
  static const xl = 20.0;
  static const pill = 999.0;
}

abstract final class AppSize {
  /// Garis pemisah setipis satu piksel logis.
  static const hairline = 1.0;

  /// Target sentuh minimum (CONTEXT 9).
  static const minTouch = 48.0;

  /// Kotak inisial operator di Profil.
  static const avatar = 48.0;

  /// Tinggi kolom pencarian yang lebih ringkas dari isian formulir.
  static const searchField = 44.0;

  /// Tinggi bilah navigasi bawah.
  static const navBar = 68.0;

  /// Tinggi segmented control RCV/INT.
  static const segment = 40.0;

  /// Lebar kolom label pada baris keterangan berpasangan.
  static const labelColumn = 104.0;

  /// Sisi bingkai bidik kamera di layar Scan.
  static const scanFrame = 240.0;

  /// Sisi ikon di dalam kotak logo.
  static const wordmarkIcon = 28.0;

  /// Lebar minimum ruang ikon di dalam isian formulir.
  static const iconSlot = 36.0;

  /// Tinggi tombol aksi utama seperti Scan, Submit, Simpan.
  static const primaryButton = 56.0;

  /// Tinggi minimum isian formulir.
  static const field = 56.0;

  /// Garis aksen jenis dokumen di tepi kiri kartu.
  static const accentBar = 4.0;

  /// Tebal batang progres di dalam kartu.
  static const progressTrack = 6.0;

  /// Tebal batang progres di layar Detail Transaksi.
  static const progressTrackLg = 8.0;

  /// Ikon di dalam pill rapat, misalnya badge di baris teks.
  static const iconXxs = 13.0;

  /// Ikon di dalam pill dan baris keterangan.
  static const iconXs = 14.0;
  static const iconSm = 18.0;

  /// Ikon di dalam baris teks, misalnya chevron pada baris daftar.
  static const iconInline = 20.0;

  /// Ikon tab di bilah navigasi bawah.
  static const iconNav = 22.0;

  /// Ikon di dalam banner koneksi.
  static const iconBanner = 16.0;
  static const iconMd = 24.0;

  /// Ikon besar di dalam state kosong dan gagal.
  static const iconXl = 40.0;
  static const iconLg = 48.0;
}

/// Tebal garis tepi. Dipakai isian formulir dan tombol bergaris.
abstract final class AppBorder {
  static const width = 1.5;

  /// Bingkai bidik kamera.
  static const thick = 3.0;
}

