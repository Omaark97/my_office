import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/data/transaction_repository.dart';
import 'package:my_office/features/transactions/domain/transaction.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_search.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

class _FlakyRepository extends InMemoryTransactionRepository {
  _FlakyRepository({super.transactions});

  bool failNextPage = false;

  @override
  Future<TransactionPage> searchTransactions(
    TransactionSearch search, {
    TransactionCursor? after,
  }) async {
    if (after != null && failNextPage) throw StateError('offline');
    return super.searchTransactions(search, after: after);
  }
}

List<Transaction> _many(int count) {
  final received = DateTime.utc(2026, 12, 1, 10);
  return [
    for (var i = 0; i < count; i++)
      Transaction(
        id: 'tx-${i.toString().padLeft(3, '0')}',
        type: TransactionType.other,
        clientName: 'Test User $i',
        status: TransactionStatus.pending,
        dateReceived: received,
        createdBy: 'test-staff-uid',
        createdAt: received,
        updatedAt: received,
      ),
  ];
}

void main() {
  late _FlakyRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _FlakyRepository();
    container = ProviderContainer.test(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(repository),
        currentUserIdProvider.overrideWithValue('test-staff-uid'),
      ],
    );
    container.listen(transactionListProvider, (_, _) {});
  });

  TransactionSearchNotifier search() =>
      container.read(transactionSearchProvider.notifier);

  Future<List<String>> listedNames() async {
    final results = await container.read(transactionListProvider.future);
    return [for (final t in results.transactions) t.clientName];
  }

  test('changing a filter reloads the list with that filter', () async {
    expect(await listedNames(), hasLength(5));

    search().setStatus(TransactionStatus.completed);
    expect(await listedNames(), ['Test User 1', 'Test User 3']);

    search().setClientName('user 3');
    expect(await listedNames(), ['Test User 3']);
  });

  test('clearing removes every filter', () async {
    search().setType(TransactionType.lienRelease);
    search().setDays(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
    expect(await listedNames(), ['Test User 3']);

    search().clear();

    expect(container.read(transactionSearchProvider).hasFilters, isFalse);
    expect(await listedNames(), hasLength(5));
  });

  test('typing only spaces or changing case does not search again', () {
    search().setClientName('user');
    final before = container.read(transactionSearchProvider);

    search().setClientName('  USER ');

    expect(
      identical(container.read(transactionSearchProvider), before),
      isTrue,
    );
  });

  test('loadMore adds the next page until there is no more', () async {
    repository = _FlakyRepository(transactions: _many(transactionPageSize + 3));
    container = ProviderContainer.test(
      overrides: [transactionRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(transactionListProvider, (_, _) {});

    final first = await container.read(transactionListProvider.future);
    expect(first.transactions, hasLength(transactionPageSize));
    expect(first.hasMore, isTrue);

    await container.read(transactionListProvider.notifier).loadMore();

    final all = container.read(transactionListProvider).value!;
    expect(all.transactions, hasLength(transactionPageSize + 3));
    expect(all.transactions.map((t) => t.id).toSet(), hasLength(53));
    expect(all.hasMore, isFalse);
  });

  test('a failed loadMore keeps the loaded list and can be retried', () async {
    repository = _FlakyRepository(transactions: _many(transactionPageSize + 3));
    container = ProviderContainer.test(
      overrides: [transactionRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(transactionListProvider, (_, _) {});
    await container.read(transactionListProvider.future);
    final notifier = container.read(transactionListProvider.notifier);

    repository.failNextPage = true;
    await notifier.loadMore();

    var results = container.read(transactionListProvider).value!;
    expect(results.loadMoreFailed, isTrue);
    expect(results.transactions, hasLength(transactionPageSize));
    expect(results.hasMore, isTrue);

    repository.failNextPage = false;
    await notifier.loadMore();

    results = container.read(transactionListProvider).value!;
    expect(results.loadMoreFailed, isFalse);
    expect(results.transactions, hasLength(transactionPageSize + 3));
  });

  test('a page that arrives after the filter changed is ignored', () async {
    repository = _FlakyRepository(transactions: _many(transactionPageSize + 3));
    container = ProviderContainer.test(
      overrides: [transactionRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(transactionListProvider, (_, _) {});
    await container.read(transactionListProvider.future);

    final loading = container.read(transactionListProvider.notifier).loadMore();
    container.read(transactionSearchProvider.notifier).setClientName('user 7');
    await loading;

    final results = await container.read(transactionListProvider.future);
    expect(results.transactions.map((t) => t.clientName), ['Test User 7']);
  });

  test('a new transaction keeps the current filters', () async {
    search().setStatus(TransactionStatus.pending);
    await listedNames();

    await container
        .read(transactionListProvider.notifier)
        .addTransaction(
          TransactionDraft(
            type: TransactionType.other,
            clientName: 'Test User 6',
            dateReceived: DateTime.utc(2026, 12, 14, 10),
          ),
        );

    expect(
      container.read(transactionSearchProvider).status,
      TransactionStatus.pending,
    );
    expect(await listedNames(), contains('Test User 6'));
    expect(await listedNames(), isNot(contains('Test User 1')));
  });
}
