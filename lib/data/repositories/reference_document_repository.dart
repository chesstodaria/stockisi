import '../../models/document_type.dart';
import '../../models/reference_document.dart';

/// Dokumen referensi RCV dan INT di gudang operator.
abstract class ReferenceDocumentRepository {
  /// Semua dokumen satu jenis di gudang operator yang belum diarsipkan,
  /// OPEN maupun SUBMITTED, terbaru dulu. Pencarian dan filter status
  /// dilakukan di layar.
  ///
  /// Setiap item sudah membawa `processedQuantity`, sehingga sisa dan
  /// progres Partial bisa dihitung tanpa panggilan lain.
  ///
  /// Melempar `DataUnavailableException` kalau gagal memuat.
  Future<List<ReferenceDocument>> getDocuments(DocumentType type);

  /// Dokumen satu jenis yang sudah diarsipkan (soft delete), terbaru dulu.
  ///
  /// Dokumen yang diarsipkan tidak dihapus dari database: stok, transaksi,
  /// dan audit tetap utuh, dan dokumen bisa dipulihkan.
  Future<List<ReferenceDocument>> getArchivedDocuments(DocumentType type);

  /// Satu dokumen dalam kondisi terbaru. Untuk INT, setiap item membawa
  /// `availableStock` (saldo saat ini) sebagai batas pengeluaran.
  ///
  /// Melempar `NotFoundException` kalau dokumen tidak ada di gudang
  /// operator atau sudah diarsipkan, dan `DataUnavailableException` kalau
  /// gagal memuat.
  Future<ReferenceDocument> getDocument(String number);

  /// Mengeluarkan dokumen dari daftar kerja tanpa menghapus datanya.
  ///
  /// Hanya berlaku untuk dokumen OPEN di gudang operator yang tidak sedang
  /// dipegang operator lain. Melempar `ConflictException` kalau aturan itu
  /// dilanggar.
  Future<void> archiveDocument(String number);

  /// Mengembalikan dokumen yang diarsipkan ke daftar kerja.
  Future<void> restoreDocument(String number);
}
