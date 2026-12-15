import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/data/firestore_transaction_repository.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/data/transaction_repository.dart';
import 'package:my_office/features/transactions/domain/received_date.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_search.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

void main() {
  final implementations = <String, TransactionRepository Function()>{
    'InMemoryTransactionRepository': () =>
        InMemoryTransactionRepository(transactions: const []),
    'FirestoreTransactionRepository': () =>
        FirestoreTransactionRepository(firestore: FakeFirebaseFirestore()),
  };

  for (final entry in implementations.entries) {
    group(entry.key, () {
      late TransactionRepository repository;

      setUp(() => repository = entry.value());

      Future<String> add(
        String clientName, {
        TransactionType type = TransactionType.other,
        DateTime? day,
        TransactionStatus? status,
      }) async {
        final id = await repository.createTransaction(
          TransactionDraft(
            type: type,
            clientName: clientName,
            dateReceived: receivedDateFor(day ?? DateTime(2026, 12, 1)),
          ),
          createdBy: 'staff-uid',
        );
        if (status != null) await repository.updateStatus(id, status);
        return id;
      }

      Future<List<String>> namesFor(TransactionSearch search) async {
        final page = await repository.searchTransactions(search);
        return [for (final t in page.transactions) t.clientName];
      }

      test('no filters gives everything, newest received first', () async {
        await add('Test User 1', day: DateTime(2026, 11, 1));
        await add('Test User 2', day: DateTime(2026, 12, 1));

        expect(await namesFor(const TransactionSearch()), [
          'Test User 2',
          'Test User 1',
        ]);
      });

      test('finds a client by the beginning of any word of the name', () async {
        await add('أحمد مصطفى');
        await add('Test User 1');

        expect(await namesFor(const TransactionSearch(clientName: 'مصطف')), [
          'أحمد مصطفى',
        ]);
        expect(await namesFor(const TransactionSearch(clientName: 'احمد')), [
          'أحمد مصطفى',
        ]);
        expect(await namesFor(const TransactionSearch(clientName: 'user')), [
          'Test User 1',
        ]);
      });

      test('finds names with and without the article', () async {
        await add('أحمد الخطيب');
        await add('El-Khatib');
        await add('Test User 1');

        expect(await namesFor(const TransactionSearch(clientName: 'خطيب')), [
          'أحمد الخطيب',
        ]);
        expect(await namesFor(const TransactionSearch(clientName: 'Khatib')), [
          'El-Khatib',
        ]);
      });

      test('every word of the query must match', () async {
        await add('Test User 1');
        await add('Test Person 2');

        expect(
          await namesFor(const TransactionSearch(clientName: 'test pers')),
          ['Test Person 2'],
        );
      });

      test('filters by type and status together', () async {
        await add('Test User 1', type: TransactionType.lienRelease);
        await add(
          'Test User 2',
          type: TransactionType.lienRelease,
          status: TransactionStatus.completed,
        );
        await add('Test User 3', status: TransactionStatus.completed);

        expect(
          await namesFor(
            const TransactionSearch(
              type: TransactionType.lienRelease,
              status: TransactionStatus.completed,
            ),
          ),
          ['Test User 2'],
        );
      });

      test('the date range includes both of its days', () async {
        await add('Test User 1', day: DateTime(2026, 11, 30));
        await add('Test User 2', day: DateTime(2026, 12, 1));
        await add('Test User 3', day: DateTime(2026, 12, 5));
        await add('Test User 4', day: DateTime(2026, 12, 6));

        expect(
          await namesFor(
            TransactionSearch(
              fromDay: DateTime(2026, 12, 1),
              toDay: DateTime(2026, 12, 5),
            ),
          ),
          ['Test User 3', 'Test User 2'],
        );
      });

      test('a name and a date range work together', () async {
        await add('Test User 1', day: DateTime(2026, 11, 1));
        await add('Test User 2', day: DateTime(2026, 12, 2));
        await add('Other Person 3', day: DateTime(2026, 12, 3));

        expect(
          await namesFor(
            TransactionSearch(
              clientName: 'test',
              fromDay: DateTime(2026, 12, 1),
            ),
          ),
          ['Test User 2'],
        );
      });

      test('pages continue after the last one, without gaps', () async {
        for (var i = 0; i < transactionPageSize + 3; i++) {
          await add('Test User $i');
        }

        final first = await repository.searchTransactions(
          const TransactionSearch(clientName: 'test'),
        );
        expect(first.transactions, hasLength(transactionPageSize));
        expect(first.hasMore, isTrue);

        final second = await repository.searchTransactions(
          const TransactionSearch(clientName: 'test'),
          after: first.next,
        );
        expect(second.transactions, hasLength(3));
        expect(second.hasMore, isFalse);

        final ids = {
          for (final t in [...first.transactions, ...second.transactions]) t.id,
        };
        expect(ids, hasLength(transactionPageSize + 3));
      });

      test('nothing found gives an empty last page', () async {
        await add('Test User 1');

        final page = await repository.searchTransactions(
          const TransactionSearch(clientName: 'nobody'),
        );

        expect(page.transactions, isEmpty);
        expect(page.hasMore, isFalse);
      });
    });
  }
}
