import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/data/category_feed.dart';
import 'package:my_office/features/transactions/data/firestore_transaction_repository.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/domain/new_document.dart';
import 'package:my_office/features/transactions/domain/transaction.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

import '../category_test_data.dart';

class _CountingTransactions extends InMemoryTransactionRepository {
  _CountingTransactions({super.transactions, super.documents});

  final lookups = <String>[];
  bool failLookups = false;

  @override
  Future<Transaction?> getTransaction(String id) async {
    if (failLookups) throw StateError('offline');
    lookups.add(id);
    return super.getTransaction(id);
  }
}

void main() {
  group('documentsInCategory', () {
    test('in memory: one category, newest first, with the parent id', () async {
      final data = CategoryTestData();

      final page = await data.transactions.documentsInCategory(
        DocumentCategory.policeReport,
        limit: 50,
      );

      expect(page.entries.map((e) => e.document.id), ['b1', 'a1']);
      expect(page.entries.map((e) => e.transactionId), ['tx-b', 'tx-a']);
      expect(page.entries.first.path, 'transactions/tx-b/documents/b1');
      expect(page.next, isNull);
    });

    test(
      'Firestore: reads every transaction\'s documents of a category',
      () async {
        final repository = FirestoreTransactionRepository(
          firestore: FakeFirebaseFirestore(),
        );
        final ids = <String>[];
        for (final name in ['Test User 1', 'Test User 2']) {
          final id = await repository.createTransaction(
            TransactionDraft(
              type: TransactionType.other,
              clientName: name,
              dateReceived: DateTime.utc(2026, 12, 1, 10),
            ),
            createdBy: 'staff-uid',
          );
          ids.add(id);
          for (final category in [
            DocumentCategory.policeReport,
            DocumentCategory.saleDeed,
          ]) {
            final documentId = repository.newDocumentId(id);
            await repository.addDocument(
              id,
              documentId,
              NewDocument(
                name: 'Page',
                mimeType: 'image/jpeg',
                sizeBytes: 10,
                category: category,
                storagePath: 'transactions/$id/documents/$documentId.jpg',
              ),
              uploadedBy: 'staff-uid',
            );
          }
        }

        final first = await repository.documentsInCategory(
          DocumentCategory.policeReport,
          limit: 1,
        );
        final second = await repository.documentsInCategory(
          DocumentCategory.policeReport,
          limit: 1,
          after: first.next,
        );

        expect(first.entries.single.transactionId, ids[1]);
        expect(second.entries.single.transactionId, ids[0]);
        expect(second.next, isNull);
        expect(
          [...first.entries, ...second.entries].map((e) => e.document.category),
          everyElement(DocumentCategory.policeReport),
        );
      },
    );
  });

  group('CategoryFeed', () {
    test('merges transaction and standalone documents, newest first', () async {
      final data = CategoryTestData();
      await data.addStandalone('Test User S1', 20);
      await data.addStandalone('Test User S2', 60);
      await data.addStandalone(
        'Test User S3',
        40,
        category: DocumentCategory.saleDeed,
      );
      final feed = CategoryFeed(
        category: DocumentCategory.policeReport,
        transactions: data.transactions,
        standalone: data.standalone,
      );

      final page = await feed.nextPage();

      expect(page.map((d) => d.clientName), [
        'Test User S2',
        'Test User B',
        'Test User S1',
        'Test User A',
      ]);
      expect(page.map((d) => d.isStandalone), [true, false, true, false]);
      expect(page[1].transactionId, 'tx-b');
      expect(feed.hasMore, isFalse);
    });

    test('pages across both sources without gaps or repeats', () async {
      final data = CategoryTestData(
        documents: {
          'tx-a': [
            for (var i = 0; i < 7; i++)
              testTransactionDocument('tx-a', 'a$i', i * 2),
          ],
        },
      );
      for (var i = 0; i < 6; i++) {
        await data.addStandalone('Test User S$i', i * 2 + 1);
      }
      final feed = CategoryFeed(
        category: DocumentCategory.policeReport,
        transactions: data.transactions,
        standalone: data.standalone,
        pageSize: 4,
      );

      final all = [];
      while (feed.hasMore) {
        final page = await feed.nextPage();
        expect(page.length, lessThanOrEqualTo(4));
        all.addAll(page);
      }

      expect(all, hasLength(13));
      final times = [for (final d in all) d.uploadedAt];
      final sorted = [...times]..sort((a, b) => b.compareTo(a));
      expect(times, sorted);
      expect({for (final d in all) d.file.storagePath}, hasLength(13));
    });

    test('looks up each transaction\'s client name once', () async {
      final transactions = _CountingTransactions(
        transactions: [testTransaction('tx-a', 'Test User A')],
        documents: {
          'tx-a': [
            for (var i = 0; i < 5; i++)
              testTransactionDocument('tx-a', 'a$i', i),
          ],
        },
      );
      final data = CategoryTestData();
      final feed = CategoryFeed(
        category: DocumentCategory.policeReport,
        transactions: transactions,
        standalone: data.standalone,
        pageSize: 2,
      );

      while (feed.hasMore) {
        for (final document in await feed.nextPage()) {
          expect(document.clientName, 'Test User A');
        }
      }

      expect(transactions.lookups, ['tx-a']);
    });

    test('an attached standalone document keeps its transaction id', () async {
      final data = CategoryTestData();
      final id = await data.addStandalone('Test User S1', 5);
      await data.standalone.attach(id, transactionId: 'tx-a', attachedBy: 'u');
      final feed = CategoryFeed(
        category: DocumentCategory.policeReport,
        transactions: data.transactions,
        standalone: data.standalone,
      );

      final attached = (await feed.nextPage()).firstWhere(
        (d) => d.isStandalone,
      );

      expect(attached.transactionId, 'tx-a');
      expect(attached.standalone!.isAttached, isTrue);
    });

    test('a failed page can be retried without losing documents', () async {
      final transactions = _CountingTransactions(
        transactions: [testTransaction('tx-a', 'Test User A')],
        documents: {
          'tx-a': [testTransactionDocument('tx-a', 'a1', 1)],
        },
      );
      final data = CategoryTestData();
      final feed = CategoryFeed(
        category: DocumentCategory.policeReport,
        transactions: transactions,
        standalone: data.standalone,
      );

      transactions.failLookups = true;
      await expectLater(feed.nextPage(), throwsStateError);
      transactions.failLookups = false;

      final page = await feed.nextPage();
      expect(page.single.clientName, 'Test User A');
    });
  });
}
