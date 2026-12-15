import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/data/firestore_transaction_mapping.dart';
import 'package:my_office/features/transactions/domain/archive_access_denied_exception.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/domain/new_document.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

TransactionDraft _draft({String clientName = 'Test User 1'}) {
  return TransactionDraft(
    type: TransactionType.lienRelease,
    clientName: clientName,
    clientPhone: '03 123 456',
    dateReceived: DateTime.utc(2024, 5, 15, 12),
  );
}

void main() {
  group('transactionFromFirestore', () {
    test('turns Timestamps into UTC DateTimes', () {
      final transaction = transactionFromFirestore('tx-1', {
        'type': 'lienRelease',
        'clientName': 'Test User 1',
        'clientNameLower': 'test user 1',
        'clientPhone': null,
        'customerId': null,
        'status': 'completed',
        'dateReceived': Timestamp.fromDate(DateTime.utc(2024, 5, 15, 12)),
        'dateCompleted': Timestamp.fromDate(DateTime.utc(2024, 5, 20, 9)),
        'createdBy': 'test-staff-uid',
        'createdAt': Timestamp.fromDate(DateTime.utc(2024, 5, 15, 12)),
        'updatedAt': Timestamp.fromDate(DateTime.utc(2024, 5, 20, 9)),
      });

      expect(transaction.id, 'tx-1');
      expect(transaction.status, TransactionStatus.completed);
      expect(transaction.dateReceived, DateTime.utc(2024, 5, 15, 12));
      expect(transaction.dateReceived.isUtc, isTrue);
      expect(transaction.dateCompleted, DateTime.utc(2024, 5, 20, 9));
    });
  });

  group('documentFromFirestore', () {
    test('turns uploadedAt into a UTC DateTime', () {
      final document = documentFromFirestore('doc-1', {
        'name': 'ID_Front.jpg',
        'mimeType': 'image/jpeg',
        'sizeBytes': 1258291,
        'category': 'identification',
        'uploadedAt': Timestamp.fromDate(DateTime.utc(2024, 5, 15, 12)),
        'uploadedBy': 'test-staff-uid',
        'storagePath': 'transactions/tx-1/documents/doc-1.jpg',
      });

      expect(document.category, DocumentCategory.identification);
      expect(document.uploadedAt, DateTime.utc(2024, 5, 15, 12));
    });
  });

  group('newTransactionToFirestore', () {
    test('adds the normalized search key', () {
      final data = newTransactionToFirestore(
        _draft(clientName: '  أَحمـد   مصطفى  '),
        createdBy: 'test-staff-uid',
      );

      expect(data['clientName'], '  أَحمـد   مصطفى  ');
      expect(data['clientNameLower'], 'احمد مصطفي');
      expect(data['clientNameWords'], containsAll(['احمد', 'مصطفي', 'مص']));
    });

    test('uses server time for createdAt and updatedAt', () {
      final data = newTransactionToFirestore(
        _draft(),
        createdBy: 'test-staff-uid',
      );

      expect(data['createdAt'], FieldValue.serverTimestamp());
      expect(data['updatedAt'], FieldValue.serverTimestamp());
      expect(data['dateCompleted'], isNull);
    });

    test('keeps dateReceived as entered and saves enums by key', () {
      final data = newTransactionToFirestore(
        _draft(),
        createdBy: 'test-staff-uid',
      );

      expect(
        data['dateReceived'],
        Timestamp.fromDate(DateTime.utc(2024, 5, 15, 12)),
      );
      expect(data['type'], 'lienRelease');
      expect(data['status'], 'pending');
      expect(data['customerId'], isNull);
      expect(data['createdBy'], 'test-staff-uid');
      expect(data['clientPhone'], '03 123 456');
    });

    test('writes exactly the fields the security rules expect', () {
      final data = newTransactionToFirestore(
        _draft(),
        createdBy: 'test-staff-uid',
      );

      expect(data.keys.toSet(), {
        'type',
        'clientName',
        'clientNameLower',
        'clientNameWords',
        'clientPhone',
        'customerId',
        'status',
        'dateReceived',
        'dateCompleted',
        'createdBy',
        'createdAt',
        'updatedAt',
      });
    });
  });

  group('detailsChangeToFirestore', () {
    test(
      'writes only the correctable fields, the search key and server time',
      () {
        final data = detailsChangeToFirestore(_draft(clientName: 'فاطمة'));

        expect(data, {
          'type': 'lienRelease',
          'clientName': 'فاطمة',
          'clientNameLower': 'فاطمه',
          'clientNameWords': ['ف', 'فا', 'فاط', 'فاطم', 'فاطمه'],
          'clientPhone': '03 123 456',
          'dateReceived': Timestamp.fromDate(DateTime.utc(2024, 5, 15, 12)),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  });

  group('statusChangeToFirestore', () {
    test('completing sets status, dateCompleted and updatedAt', () {
      expect(statusChangeToFirestore(TransactionStatus.completed), {
        'status': 'completed',
        'updatedAt': FieldValue.serverTimestamp(),
        'dateCompleted': FieldValue.serverTimestamp(),
      });
    });

    test('cancelling sets only status and updatedAt', () {
      expect(statusChangeToFirestore(TransactionStatus.cancelled), {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  });

  group('repositoryErrorFrom', () {
    test('permission-denied means no access to the archive', () {
      final error = repositoryErrorFrom(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );

      expect(error, isA<ArchiveAccessDeniedException>());
    });

    test('not-found becomes a StateError', () {
      final error = repositoryErrorFrom(
        FirebaseException(plugin: 'cloud_firestore', code: 'not-found'),
      );

      expect(error, isA<StateError>());
    });

    test('other errors are passed on unchanged', () {
      final original = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );

      expect(repositoryErrorFrom(original), same(original));
    });
  });

  group('newDocumentToFirestore', () {
    final document = NewDocument(
      name: 'Vehicle Sale Deeds 2026-11-15 10.30 (1).jpg',
      mimeType: 'image/jpeg',
      sizeBytes: 420000,
      category: DocumentCategory.saleDeed,
      storagePath: 'transactions/tx-1/documents/doc-1.jpg',
    );

    test('writes exactly the fields the security rules expect', () {
      final data = newDocumentToFirestore(document, uploadedBy: 'staff-uid');

      expect(data, {
        'name': 'Vehicle Sale Deeds 2026-11-15 10.30 (1).jpg',
        'mimeType': 'image/jpeg',
        'sizeBytes': 420000,
        'category': 'saleDeed',
        'uploadedAt': FieldValue.serverTimestamp(),
        'uploadedBy': 'staff-uid',
        'storagePath': 'transactions/tx-1/documents/doc-1.jpg',
      });
    });
  });
}
