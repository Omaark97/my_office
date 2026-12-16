import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/domain/document_storage.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';

void main() {
  final uploaded = DateTime.utc(2026, 12, 15, 9);

  StandaloneDocument document({String? transactionId}) => StandaloneDocument(
    id: 'doc-1',
    name: 'Police Report 2026-12-15',
    mimeType: 'image/jpeg',
    sizeBytes: 1200,
    category: DocumentCategory.policeReport,
    storagePath: 'standaloneDocuments/doc-1.jpg',
    clientName: 'Test User 1',
    note: 'Front page',
    uploadedAt: uploaded,
    uploadedBy: 'staff-uid',
    transactionId: transactionId,
  );

  test('round-trips through a map', () {
    final original = document(transactionId: 'tx-1');

    final copy = StandaloneDocument.fromMap('doc-1', original.toMap());

    expect(copy.toMap(), original.toMap());
    expect(copy.isAttached, isTrue);
    expect(copy.isPdf, isFalse);
  });

  test('a new document is not attached and not corrected', () {
    final fresh = document();

    expect(fresh.isAttached, isFalse);
    expect(fresh.correctedAt, isNull);
    expect(fresh.correctedBy, isNull);
  });

  test('unknown categories are refused when reading', () {
    final map = document().toMap()..['category'] = 'spaceship';

    expect(
      () => StandaloneDocument.fromMap('doc-1', map),
      throwsFormatException,
    );
  });

  test('standalone files live in their own folder', () {
    expect(
      standaloneDocumentPath(documentId: 'abc', extension: 'pdf'),
      'standaloneDocuments/abc.pdf',
    );
  });

  test('cleaning trims the name and turns a blank note into none', () {
    final cleaned = const StandaloneDetails(
      clientName: '  Test User 1 ',
      note: '   ',
      category: DocumentCategory.other,
    ).cleaned();

    expect(cleaned.clientName, 'Test User 1');
    expect(cleaned.note, isNull);
    expect(
      const StandaloneDetails(
        clientName: 'Test User 1',
        note: ' Copy for the file ',
        category: DocumentCategory.other,
      ).cleaned().note,
      'Copy for the file',
    );
  });

  test('the client name is required, Arabic or English, at most 100', () {
    expect(validateStandaloneClientName(''), isNotNull);
    expect(validateStandaloneClientName(' -- '), isNotNull);
    expect(validateStandaloneClientName('أحمد'), isNull);
    expect(validateStandaloneClientName('Test User 1'), isNull);
    expect(validateStandaloneClientName('a' * 101), isNotNull);
  });

  test('the note is optional and at most 200 characters', () {
    expect(validateStandaloneNote(null), isNull);
    expect(validateStandaloneNote(''), isNull);
    expect(validateStandaloneNote('n' * 200), isNull);
    expect(validateStandaloneNote('n' * 201), isNotNull);
  });
}
