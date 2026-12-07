import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/draft.dart';
import '../../services/session_store.dart';
import '../repositories/draft_repository.dart';

/// Tempat menyimpan teks kecil di perangkat. Dipisah dari [SessionStore]
/// supaya draf dan sesi tidak saling bergantung, dan supaya test bisa
/// memakai penyimpanan di memori tanpa plugin platform.
abstract class DraftStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Draf di `flutter_secure_storage`, sama seperti sesi: Keystore di Android,
/// penyimpanan browser terenkripsi di web.
class SecureDraftStorage implements DraftStorage {
  final FlutterSecureStorage _storage;

  SecureDraftStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      // Penyimpanan rusak atau tidak bisa dibaca: anggap belum ada draf.
      return null;
    }
  }

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: value);
    }
  }
}

/// Penyimpanan di memori, untuk test.
class MemoryDraftStorage implements DraftStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

/// Draf transaksi di perangkat, tanpa server.
///
/// `CONTEXT` §8 mencatat bahwa tempat draf belum diputuskan kelompok. Sampai
/// keputusan itu diambil, draf disimpan di perangkat seperti teks laporan,
/// per NIK operator, sehingga tetap ada setelah app ditutup atau halaman web
/// dimuat ulang. Kontraknya sama, jadi memindahkannya ke Supabase nanti tidak
/// menyentuh layar.
class LocalDraftRepository implements DraftRepository {
  static const _keyPrefix = 'stockisi_drafts_';

  final SessionStore _session;
  final DraftStorage _storage;

  /// Cache per NIK supaya daftar dokumen dan detail tidak membaca
  /// penyimpanan berkali-kali dalam satu sesi.
  final Map<String, Map<String, Draft>> _cache = {};

  LocalDraftRepository(this._session, [DraftStorage? storage])
      : _storage = storage ?? SecureDraftStorage();

  Future<String> _nik() async => await _session.readNik() ?? '';

  Future<Map<String, Draft>> _store() async {
    final nik = await _nik();
    final cached = _cache[nik];
    if (cached != null) return cached;

    final map = <String, Draft>{};
    final raw = await _storage.read('$_keyPrefix$nik');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = (jsonDecode(raw) as Map).cast<String, dynamic>();
        for (final entry in decoded.entries) {
          map[entry.key] = _draftFromJson(
            entry.key,
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      } catch (_) {
        // Isi rusak: mulai dari kosong, jangan sampai app gagal dibuka.
      }
    }
    _cache[nik] = map;
    return map;
  }

  Future<void> _persist(Map<String, Draft> store) async {
    final nik = await _nik();
    if (store.isEmpty) {
      await _storage.write('$_keyPrefix$nik', null);
      return;
    }
    await _storage.write(
      '$_keyPrefix$nik',
      jsonEncode({
        for (final entry in store.entries)
          entry.key: _draftToJson(entry.value),
      }),
    );
  }

  @override
  Future<Draft?> getDraft(String documentNumber) async {
    final store = await _store();
    return store[documentNumber];
  }

  @override
  Future<Set<String>> getDocumentNumbersWithDraft() async {
    final store = await _store();
    return store.keys.toSet();
  }

  @override
  Future<void> saveDraft(Draft draft) async {
    final store = await _store();
    store[draft.documentNumber] = draft;
    await _persist(store);
  }

  @override
  Future<void> deleteDraft(String documentNumber) async {
    final store = await _store();
    if (store.remove(documentNumber) != null) await _persist(store);
  }

  static Map<String, dynamic> _draftToJson(Draft draft) => {
        'version': draft.basedOnVersion,
        'updated_at': draft.updatedAt.toIso8601String(),
        'lines': {
          for (final line in draft.lines.values)
            line.itemCode: {
              'quantity': line.quantity,
              'unavailable': line.markedUnavailable,
            },
        },
      };

  static Draft _draftFromJson(
    String documentNumber,
    Map<String, dynamic> json,
  ) {
    final lines = (json['lines'] as Map?) ?? const {};
    return Draft(
      documentNumber: documentNumber,
      basedOnVersion: json['version'] as int? ?? 0,
      lines: {
        for (final entry in lines.entries)
          entry.key as String: DraftLine(
            itemCode: entry.key as String,
            quantity:
                ((entry.value as Map)['quantity'] as int?) ?? 0,
            markedUnavailable:
                ((entry.value as Map)['unavailable'] as bool?) ?? false,
          ),
      },
      updatedAt:
          DateTime.tryParse(json['updated_at'] as String? ?? '') ??
              DateTime.now(),
    );
  }
}
