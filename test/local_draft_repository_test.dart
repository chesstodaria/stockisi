import 'package:flutter_test/flutter_test.dart';
import 'package:stockisi/data/local/local_draft_repository.dart';
import 'package:stockisi/models/draft.dart';
import 'package:stockisi/services/session_store.dart';

Draft _draft(String document, int version) => Draft(
      documentNumber: document,
      basedOnVersion: version,
      lines: const {
        'BRG-0001': DraftLine(itemCode: 'BRG-0001', quantity: 5),
        'BRG-0002': DraftLine(
          itemCode: 'BRG-0002',
          quantity: 0,
          markedUnavailable: true,
        ),
      },
      updatedAt: DateTime(2026, 12, 7, 10, 30),
    );

void main() {
  test('draf bertahan setelah repository dibuat ulang', () async {
    final session = InMemorySessionStore();
    await session.writeNik('210457');
    final storage = MemoryDraftStorage();

    await LocalDraftRepository(session, storage).saveDraft(_draft('PO-1', 2));

    // Instance baru meniru app yang dibuka ulang: cache kosong, isi dibaca
    // dari penyimpanan.
    final reopened = LocalDraftRepository(session, storage);
    final draft = await reopened.getDraft('PO-1');

    expect(draft, isNotNull);
    expect(draft!.basedOnVersion, 2);
    expect(draft.lines['BRG-0001']!.quantity, 5);
    expect(draft.lines['BRG-0002']!.markedUnavailable, isTrue);
    expect(draft.updatedAt, DateTime(2026, 12, 7, 10, 30));
    expect(await reopened.getDocumentNumbersWithDraft(), {'PO-1'});
  });

  test('draf dipisah per NIK', () async {
    final session = InMemorySessionStore();
    final storage = MemoryDraftStorage();

    await session.writeNik('210457');
    await LocalDraftRepository(session, storage).saveDraft(_draft('PO-1', 0));

    await session.writeNik('210512');
    final other = LocalDraftRepository(session, storage);
    expect(await other.getDraft('PO-1'), isNull);
    expect(await other.getDocumentNumbersWithDraft(), isEmpty);

    await session.writeNik('210457');
    expect(
      await LocalDraftRepository(session, storage).getDraft('PO-1'),
      isNotNull,
    );
  });

  test('menghapus draf terakhir membersihkan penyimpanan', () async {
    final session = InMemorySessionStore();
    await session.writeNik('210457');
    final storage = MemoryDraftStorage();
    final repository = LocalDraftRepository(session, storage);

    await repository.saveDraft(_draft('PO-1', 0));
    await repository.deleteDraft('PO-1');

    expect(await repository.getDraft('PO-1'), isNull);
    expect(storage.values, isEmpty);
    expect(
      await LocalDraftRepository(session, storage).getDraft('PO-1'),
      isNull,
    );
  });

  test('isi penyimpanan yang rusak dianggap belum ada draf', () async {
    final session = InMemorySessionStore();
    await session.writeNik('210457');
    final storage = MemoryDraftStorage()
      ..values['stockisi_drafts_210457'] = '{bukan json';

    final repository = LocalDraftRepository(session, storage);
    expect(await repository.getDraft('PO-1'), isNull);
    expect(await repository.getDocumentNumbersWithDraft(), isEmpty);
  });
}
