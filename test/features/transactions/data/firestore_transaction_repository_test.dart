import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/data/firestore_transaction_repository.dart';
import 'package:my_office/features/transactions/data/transaction_repository.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/domain/new_document.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';
import 'package:my_office/features/transactions/domain/transaction_search.dart';

Map<String, dynamic> _savedTransaction({
  required String clientName,
  required DateTime dateReceived,
  String status = 'pending',
}) {
  final time = Timestamp.fromDate(dateReceived);
  return {
    'type': 'other',
    'clientName': clientName,
    'clientNameLower': clientName.toLowerCase(),
    'clientPhone': null,
    'customerId': null,
    'status': status,
    'dateReceived': time,
    'dateCompleted': null,
    'createdBy': 'test-staff-uid',
    'createdAt': time,
    'updatedAt': time,
  };
}

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreTransactionRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreTransactionRepository(firestore: firestore);
  });

  CollectionReference<Map<String, dynamic>> transactions() =>
      firestore.collection('transactions');

  group('searchTransactions without filters', () {
    test('returns an empty list when there are none', () async {
      expect(
        (await repository.searchTransactions(
          const TransactionSearch(),
        )).transactions,
        isEmpty,
      );
    });

    test('returns transactions newest received first', () async {
      await transactions()
          .doc('old')
          .set(
            _savedTransaction(
              clientName: 'Test User 1',
              dateReceived: DateTime.utc(2024, 4, 15, 12),
            ),
          );
      await transactions()
          .doc('new')
          .set(
            _savedTransaction(
              clientName: 'Test User 2',
              dateReceived: DateTime.utc(2024, 6, 1, 12),
            ),
          );

      final result = (await repository.searchTransactions(
        const TransactionSearch(),
      )).transactions;

      expect(result.map((t) => t.id), ['new', 'old']);
      expect(result.first.dateReceived, DateTime.utc(2024, 6, 1, 12));
    });

    test('returns at most one page', () async {
      for (var i = 0; i < transactionPageSize + 3; i++) {
        await transactions()
            .doc('tx-$i')
            .set(
              _savedTransaction(
                clientName: 'Test User $i',
                dateReceived: DateTime.utc(
                  2024,
                  1,
                  1,
                  12,
                ).add(Duration(days: i)),
              ),
            );
      }

      final result = (await repository.searchTransactions(
        const TransactionSearch(),
      )).transactions;

      expect(result, hasLength(transactionPageSize));
    });
  });

  group('getDocuments', () {
    test('returns the documents of one transaction, oldest first', () async {
      final documents = transactions().doc('tx-1').collection('documents');
      Map<String, dynamic> document(String name, DateTime uploadedAt) => {
        'name': name,
        'mimeType': 'image/jpeg',
        'sizeBytes': 1000,
        'category': 'identification',
        'uploadedAt': Timestamp.fromDate(uploadedAt),
        'uploadedBy': 'test-staff-uid',
        'storagePath': 'transactions/tx-1/documents/$name',
      };
      await documents
          .doc('b')
          .set(document('Second.jpg', DateTime.utc(2024, 5, 16)));
      await documents
          .doc('a')
          .set(document('First.jpg', DateTime.utc(2024, 5, 15)));

      final result = await repository.getDocuments('tx-1');

      expect(result.map((d) => d.name), ['First.jpg', 'Second.jpg']);
      expect(await repository.getDocuments('other'), isEmpty);
    });
  });

  group('updateStatus', () {
    setUp(() async {
      await transactions()
          .doc('tx-1')
          .set(
            _savedTransaction(
              clientName: 'Test User 1',
              dateReceived: DateTime.utc(2024, 5, 15, 12),
            ),
          );
    });

    Future<Map<String, dynamic>> saved() async =>
        (await transactions().doc('tx-1').get()).data()!;

    test('completing sets status, dateCompleted and updatedAt', () async {
      await repository.updateStatus('tx-1', TransactionStatus.completed);

      final data = await saved();
      expect(data['status'], 'completed');
      expect(data['dateCompleted'], isA<Timestamp>());
      expect(data['updatedAt'], isNot(data['createdAt']));
    });

    test('cancelling leaves dateCompleted empty', () async {
      await repository.updateStatus('tx-1', TransactionStatus.cancelled);

      final data = await saved();
      expect(data['status'], 'cancelled');
      expect(data['dateCompleted'], isNull);
    });

    test('does not touch the other fields', () async {
      final before = await saved();

      await repository.updateStatus('tx-1', TransactionStatus.completed);

      final after = await saved();
      for (final field in [
        'type',
        'clientName',
        'clientNameLower',
        'dateReceived',
        'createdBy',
        'createdAt',
      ]) {
        expect(after[field], before[field], reason: field);
      }
    });

    test('throws a StateError for an unknown id', () async {
      expect(
        () => repository.updateStatus('nope', TransactionStatus.completed),
        throwsStateError,
      );
    });
  });

  group('createTransaction', () {
    final draft = TransactionDraft(
      type: TransactionType.privateCarOwnershipTransfer,
      clientName: 'فاطمة أحمد',
      clientPhone: '03 123 456',
      dateReceived: DateTime.utc(2024, 7, 1, 12),
    );

    test('saves a pending transaction and returns its id', () async {
      final id = await repository.createTransaction(
        draft,
        createdBy: 'test-staff-uid',
      );

      final saved = (await transactions().doc(id).get()).data()!;
      expect(saved['status'], 'pending');
      expect(saved['clientNameLower'], 'فاطمه احمد');
      expect(saved['createdBy'], 'test-staff-uid');
      expect(saved['createdAt'], isA<Timestamp>());
      expect(saved['customerId'], isNull);
    });

    test(
      'can be read back with getTransaction and searchTransactions',
      () async {
        final id = await repository.createTransaction(
          draft,
          createdBy: 'test-staff-uid',
        );

        final readBack = await repository.getTransaction(id);
        expect(readBack!.id, id);
        expect(readBack.clientName, 'فاطمة أحمد');
        expect(readBack.clientPhone, '03 123 456');
        expect(readBack.type, TransactionType.privateCarOwnershipTransfer);
        expect(readBack.dateReceived, DateTime.utc(2024, 7, 1, 12));
        expect(
          (await repository.searchTransactions(
            const TransactionSearch(),
          )).transactions.single.id,
          id,
        );
      },
    );
  });

  group('getTransaction', () {
    test('returns null for an unknown id', () async {
      expect(await repository.getTransaction('nope'), isNull);
    });

    test('finds a transaction older than the first page', () async {
      for (var i = 0; i < transactionPageSize; i++) {
        await transactions()
            .doc('recent-$i')
            .set(
              _savedTransaction(
                clientName: 'Test User $i',
                dateReceived: DateTime.utc(
                  2024,
                  1,
                  1,
                  12,
                ).add(Duration(days: i)),
              ),
            );
      }
      await transactions()
          .doc('old-paper-file')
          .set(
            _savedTransaction(
              clientName: 'Test User Old',
              dateReceived: DateTime.utc(1985, 3, 1, 12),
            ),
          );

      final page = (await repository.searchTransactions(
        const TransactionSearch(),
      )).transactions;
      final old = await repository.getTransaction('old-paper-file');

      expect(page.map((t) => t.id), isNot(contains('old-paper-file')));
      expect(old!.clientName, 'Test User Old');
    });
  });

  group('updateDetails', () {
    setUp(() async {
      await transactions()
          .doc('tx-1')
          .set(
            _savedTransaction(
              clientName: 'Test User 1',
              dateReceived: DateTime.utc(2024, 5, 15, 12),
            ),
          );
    });

    test('changes the details and the search key', () async {
      await repository.updateDetails(
        'tx-1',
        TransactionDraft(
          type: TransactionType.lienRelease,
          clientName: 'أحمد',
          clientPhone: '71 123 456',
          dateReceived: DateTime.utc(2023, 2, 1, 12),
        ),
      );

      final saved = (await transactions().doc('tx-1').get()).data()!;
      expect(saved['clientName'], 'أحمد');
      expect(saved['clientNameLower'], 'احمد');
      expect(saved['clientPhone'], '71 123 456');
      expect(saved['type'], 'lienRelease');
      expect(
        saved['dateReceived'],
        Timestamp.fromDate(DateTime.utc(2023, 2, 1, 12)),
      );
      expect(saved['status'], 'pending');
      expect(saved['createdBy'], 'test-staff-uid');
    });

    test('throws a StateError for an unknown id', () async {
      expect(
        () => repository.updateDetails(
          'nope',
          TransactionDraft(
            type: TransactionType.other,
            clientName: 'Test User 9',
            dateReceived: DateTime.utc(2024, 1, 1, 12),
          ),
        ),
        throwsStateError,
      );
    });
  });

  group('documents', () {
    test('newDocumentId gives a Firestore-style 20 character id', () {
      final id = repository.newDocumentId('tx-1');

      expect(id, matches(RegExp(r'^[A-Za-z0-9]{20}$')));
      expect(repository.newDocumentId('tx-1'), isNot(id));
    });

    test('addDocument saves the details under that id', () async {
      final id = repository.newDocumentId('tx-1');

      await repository.addDocument(
        'tx-1',
        id,
        NewDocument(
          name: 'Deed.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 1200,
          category: DocumentCategory.saleDeed,
          storagePath: 'transactions/tx-1/documents/$id.pdf',
        ),
        uploadedBy: 'test-staff-uid',
      );

      final saved = (await repository.getDocuments('tx-1')).single;
      expect(saved.id, id);
      expect(saved.name, 'Deed.pdf');
      expect(saved.category, DocumentCategory.saleDeed);
      expect(saved.uploadedBy, 'test-staff-uid');
      expect(saved.storagePath, 'transactions/tx-1/documents/$id.pdf');
    });
  });
}
