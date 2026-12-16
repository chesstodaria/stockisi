import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/draft.dart';
import '../repositories/draft_repository.dart';
import '../repository_exceptions.dart';

/// Draf transaksi di Supabase (tabel `transaction_drafts` dan
/// `transaction_draft_items`).
///
/// Baca lewat PostgREST; RLS membatasi ke draf milik operator yang login.
/// Tulis dan hapus lewat RPC `save_draft` / `delete_draft`, karena tabel
/// publik hanya punya policy SELECT.
class SupabaseDraftRepository implements DraftRepository {
  final SupabaseClient _client;

  SupabaseDraftRepository(this._client);

  static const _select = 'document_number, based_on_version, updated_at, '
      'transaction_draft_items(item_code, quantity, marked_unavailable)';

  @override
  Future<Draft?> getDraft(String documentNumber) async {
    try {
      final row = await _client
          .from('transaction_drafts')
          .select(_select)
          .eq('document_number', documentNumber)
          .maybeSingle();
      if (row == null) return null;
      return _map((row as Map).cast<String, dynamic>());
    } on PostgrestException {
      throw const DataUnavailableException();
    } catch (_) {
      throw const DataUnavailableException();
    }
  }

  @override
  Future<Set<String>> getDocumentNumbersWithDraft() async {
    try {
      final rows = await _client
          .from('transaction_drafts')
          .select('document_number');
      return {
        for (final row in rows)
          (row as Map)['document_number'] as String,
      };
    } on PostgrestException {
      throw const DataUnavailableException();
    } catch (_) {
      throw const DataUnavailableException();
    }
  }

  @override
  Future<void> saveDraft(Draft draft) async {
    try {
      await _client.rpc('save_draft', params: {
        'p_document_number': draft.documentNumber,
        'p_based_on_version': draft.basedOnVersion,
        'p_lines': [
          for (final line in draft.lines.values)
            {
              'item_code': line.itemCode,
              'quantity': line.quantity,
              'marked_unavailable': line.markedUnavailable,
            },
        ],
      });
    } on PostgrestException catch (e) {
      throw _mapError(e.message);
    } catch (_) {
      throw const DataUnavailableException();
    }
  }

  @override
  Future<void> deleteDraft(String documentNumber) async {
    try {
      await _client.rpc('delete_draft', params: {
        'p_document_number': documentNumber,
      });
    } on PostgrestException catch (e) {
      throw _mapError(e.message);
    } catch (_) {
      throw const DataUnavailableException();
    }
  }

  static RepositoryException _mapError(String message) {
    if (message.contains('NOT_SIGNED_IN')) return const NotSignedInException();
    if (message.contains('NOT_FOUND')) return const NotFoundException();
    if (message.contains('DOCUMENT_CHANGED')) {
      return const SubmitException(SubmitFailure.documentChanged);
    }
    if (message.contains('ALREADY_SUBMITTED')) {
      return const SubmitException(SubmitFailure.documentAlreadySubmitted);
    }
    if (message.contains('DOCUMENT_ARCHIVED')) {
      return const ConflictException(
          'Dokumen sudah diarsipkan dan tidak bisa diubah.');
    }
    return const DataUnavailableException();
  }

  static Draft _map(Map<String, dynamic> json) {
    final rows = (json['transaction_draft_items'] as List?) ?? const [];
    final lines = <String, DraftLine>{};
    for (final row in rows) {
      if (row is! Map) continue;
      final itemCode = row['item_code'] as String?;
      if (itemCode == null) continue;
      lines[itemCode] = DraftLine(
        itemCode: itemCode,
        quantity: row['quantity'] as int? ?? 0,
        markedUnavailable: row['marked_unavailable'] as bool? ?? false,
      );
    }

    return Draft(
      documentNumber: json['document_number'] as String,
      basedOnVersion: json['based_on_version'] as int,
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
      lines: lines,
    );
  }
}
