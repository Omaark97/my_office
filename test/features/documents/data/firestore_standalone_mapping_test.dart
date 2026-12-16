import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/data/firestore_standalone_mapping.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';

void main() {
  const details = StandaloneDetails(
    clientName: 'أحمد الخطيب',
    note: 'Copy',
    category: DocumentCategory.identification,
  );
  const document = NewStandaloneDocument(
    name: 'Identification Documents 2026-12-15',
    mimeType: 'image/jpeg',
    sizeBytes: 1200,
    storagePath: 'standaloneDocuments/doc-1.jpg',
    details: details,
  );

  test('a new document writes exactly the fields the rules expect', () {
    final data = newStandaloneToFirestore(document, uploadedBy: 'staff-uid');

    expect(data.keys.toSet(), {
      'name',
      'mimeType',
      'sizeBytes',
      'storagePath',
      'category',
      'clientName',
      'clientNameLower',
      'clientNameWords',
      'note',
      'uploadedAt',
      'uploadedBy',
      'transactionId',
      'attachedAt',
      'attachedBy',
      'correctedAt',
      'correctedBy',
    });
    expect(data['clientNameLower'], 'احمد الخطيب');
    expect(data['clientNameWords'], containsAll(['احمد', 'الخطيب', 'خطيب']));
    expect(data['category'], 'identification');
    expect(data['uploadedAt'], FieldValue.serverTimestamp());
    expect(data['transactionId'], isNull);
    expect(data['correctedAt'], isNull);
  });

  test('a correction writes only name, keys, note, category and who', () {
    final data = standaloneCorrectionToFirestore(
      details,
      correctedBy: 'staff-uid',
    );

    expect(data.keys.toSet(), {
      'category',
      'clientName',
      'clientNameLower',
      'clientNameWords',
      'note',
      'correctedAt',
      'correctedBy',
    });
    expect(data['correctedAt'], FieldValue.serverTimestamp());
  });

  test('attaching writes only the transaction and who, at server time', () {
    expect(
      standaloneAttachToFirestore(transactionId: 'tx-1', attachedBy: 'u'),
      {
        'transactionId': 'tx-1',
        'attachedAt': FieldValue.serverTimestamp(),
        'attachedBy': 'u',
      },
    );
  });

  test('reading turns Timestamps into UTC DateTimes', () {
    final read = standaloneFromFirestore('doc-1', {
      'name': 'n',
      'mimeType': 'application/pdf',
      'sizeBytes': 10,
      'category': 'other',
      'storagePath': 'standaloneDocuments/doc-1.pdf',
      'clientName': 'Test User 1',
      'clientNameLower': 'test user 1',
      'clientNameWords': ['t'],
      'note': null,
      'uploadedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 15, 9)),
      'uploadedBy': 'u',
      'transactionId': null,
      'attachedAt': null,
      'attachedBy': null,
      'correctedAt': null,
      'correctedBy': null,
    });

    expect(read.uploadedAt, DateTime.utc(2026, 12, 15, 9));
    expect(read.isPdf, isTrue);
  });
}
