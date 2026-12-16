import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockisi/data/mock/mock_repositories.dart';
import 'package:stockisi/data/mock/mock_seed.dart';
import 'package:stockisi/data/repository_exceptions.dart';
import 'package:stockisi/models/document_type.dart';

import 'helpers.dart';

/// Bukti bahwa aplikasi punya dua jenis hapus yang berbeda:
///
/// * **Hapus draf** — DELETE permanen pada data draf milik operator sendiri.
///   Dokumen, stok, transaksi, dan audit tidak berubah.
/// * **Arsipkan** — soft delete dokumen: keluar dari daftar kerja, tetap
///   tersimpan, dan bisa dipulihkan.
void main() {
  testWidgets('hapus draf: konfirmasi menghapus draf dan penandanya',
      (tester) async {
    final backend = await pumpSignedIn(tester);
    await tapAndSettle(tester, find.text('INT · Intransit'));

    expect(find.text(MockDoc.intWithDraft), findsOneWidget);
    expect(find.text('Ada draf'), findsOneWidget);

    await tapAndSettle(tester, find.text('Hapus draf'));
    expect(find.text('Hapus draf?'), findsOneWidget);

    await tapAndSettle(
        tester, find.widgetWithText(FilledButton, 'Hapus draf'));

    expect(find.text('Draf ${MockDoc.intWithDraft} dihapus.'), findsOneWidget);
    expect(find.text('Ada draf'), findsNothing);
    expect(
      backend.draftsOf(MockNik.budi).containsKey(MockDoc.intWithDraft),
      isFalse,
    );
    expect(
      backend.auditEvents.any((e) => e.action == 'delete_draft'),
      isTrue,
    );
  });

  testWidgets('hapus draf: Batal menyisakan draf', (tester) async {
    final backend = await pumpSignedIn(tester);
    await tapAndSettle(tester, find.text('INT · Intransit'));

    await tapAndSettle(tester, find.text('Hapus draf'));
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Batal'));

    expect(find.text('Ada draf'), findsOneWidget);
    expect(
      backend.draftsOf(MockNik.budi).containsKey(MockDoc.intWithDraft),
      isTrue,
    );
  });

  testWidgets('arsipkan dari detail: pindah ke bagian Diarsipkan, bisa dipulihkan',
      (tester) async {
    final backend = await pumpSignedIn(tester);
    await openDocument(tester, MockDoc.rcvSmall);

    await tapAndSettle(tester, find.byTooltip('Arsipkan dokumen'));
    expect(find.text('Arsipkan dokumen?'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Arsipkan'));

    // Kembali ke daftar dan dokumen pindah ke bagian arsip.
    expect(backend.documents[MockDoc.rcvSmall]!.archived, isTrue);
    await tester.scrollUntilVisible(
        find.textContaining('DIARSIPKAN'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('DIARSIPKAN'), findsOneWidget);
    expect(find.text(MockDoc.rcvSmall), findsOneWidget);

    await tapAndSettle(tester, find.text('Pulihkan'));

    expect(backend.documents[MockDoc.rcvSmall]!.archived, isFalse);
    expect(find.textContaining('DIARSIPKAN'), findsNothing);
    expect(
      backend.auditEvents.where((e) => e.action == 'restore'),
      isNotEmpty,
    );
  });

  test('dokumen selesai tidak bisa diarsipkan', () async {
    final backend = createSeededBackend(latency: Duration.zero);
    final repos = createMockRepositories(backend);
    backend.currentOperator = backend.accounts[MockNik.budi]!.profile;

    final submitted = backend.documents.values.firstWhere(
      (d) => d.warehouseCode == 'WH01' && d.status == DocumentStatus.submitted,
    );

    await expectLater(
      repos.documents.archiveDocument(submitted.number),
      throwsA(isA<ConflictException>()),
    );
    expect(backend.documents[submitted.number]!.archived, isFalse);
  });

  test('dokumen gudang lain tidak bisa diarsipkan', () async {
    final backend = createSeededBackend(latency: Duration.zero);
    final repos = createMockRepositories(backend);
    backend.currentOperator = backend.accounts[MockNik.budi]!.profile;

    await expectLater(
      repos.documents.archiveDocument(MockDoc.otherWarehouseRcv),
      throwsA(isA<NotFoundException>()),
    );
  });
}
