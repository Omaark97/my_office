import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/firestore_transaction_repository.dart';
import '../data/transaction_repository.dart';
import '../domain/client_name_words.dart';
import '../domain/transaction.dart';
import '../domain/transaction_document.dart';
import '../domain/transaction_draft.dart';
import '../domain/transaction_search.dart';
import '../domain/transaction_status.dart';
import '../domain/transaction_type.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => FirestoreTransactionRepository(),
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum TransactionListScope { home, attachPicker }

final transactionSearchFamily =
    NotifierProvider.family<
      TransactionSearchNotifier,
      TransactionSearch,
      TransactionListScope
    >(TransactionSearchNotifier.new);

final transactionSearchProvider = transactionSearchFamily(
  TransactionListScope.home,
);

class TransactionSearchNotifier extends Notifier<TransactionSearch> {
  TransactionSearchNotifier(this.scope);

  final TransactionListScope scope;

  @override
  TransactionSearch build() => const TransactionSearch();

  void setClientName(String clientName) {
    if (listEquals(searchWordsOf(clientName), state.nameWords)) return;
    state = state.withClientName(clientName);
  }

  void setType(TransactionType? type) => state = state.withType(type);

  void setStatus(TransactionStatus? status) => state = state.withStatus(status);

  void setDays(DateTime? fromDay, DateTime? toDay) =>
      state = state.withDays(fromDay, toDay);

  void clear() => state = const TransactionSearch();
}

class TransactionResults {
  const TransactionResults({
    required this.transactions,
    this.next,
    this.isLoadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<Transaction> transactions;
  final TransactionCursor? next;
  final bool isLoadingMore;
  final bool loadMoreFailed;

  bool get hasMore => next != null;
}

final transactionListFamily =
    AsyncNotifierProvider.family<
      TransactionListNotifier,
      TransactionResults,
      TransactionListScope
    >(TransactionListNotifier.new);

final transactionListProvider = transactionListFamily(
  TransactionListScope.home,
);

final transactionProvider = FutureProvider.family<Transaction?, String>(
  (ref, id) => ref.watch(transactionRepositoryProvider).getTransaction(id),
);

class TransactionListNotifier extends AsyncNotifier<TransactionResults> {
  TransactionListNotifier(this.scope);

  final TransactionListScope scope;

  @override
  Future<TransactionResults> build() async {
    final search = ref.watch(transactionSearchFamily(scope));
    final page = await ref
        .watch(transactionRepositoryProvider)
        .searchTransactions(search);
    return TransactionResults(transactions: page.transactions, next: page.next);
  }

  TransactionRepository get _repository =>
      ref.read(transactionRepositoryProvider);

  bool _stillShowing(TransactionResults results) =>
      ref.mounted && !state.isLoading && identical(state.value, results);

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    final loading = TransactionResults(
      transactions: current.transactions,
      next: current.next,
      isLoadingMore: true,
    );
    state = AsyncData(loading);
    try {
      final page = await _repository.searchTransactions(
        ref.read(transactionSearchFamily(scope)),
        after: current.next,
      );
      if (!_stillShowing(loading)) return;
      state = AsyncData(
        TransactionResults(
          transactions: [...current.transactions, ...page.transactions],
          next: page.next,
        ),
      );
    } catch (_) {
      if (!_stillShowing(loading)) return;
      state = AsyncData(
        TransactionResults(
          transactions: current.transactions,
          next: current.next,
          loadMoreFailed: true,
        ),
      );
    }
  }

  Future<String> addTransaction(TransactionDraft draft) async {
    final createdBy = ref.read(currentUserIdProvider);
    if (createdBy == null) {
      throw StateError('Sign in before adding a transaction');
    }
    final id = await _repository.createTransaction(
      draft.cleaned(),
      createdBy: createdBy,
    );
    _reload(id);
    return id;
  }

  Future<void> updateDetails(String id, TransactionDraft draft) async {
    await _requirePending(id, action: 'edited');
    await _repository.updateDetails(id, draft.cleaned());
    _reload(id);
  }

  Future<void> markCompleted(String id) async {
    await _requirePending(id, action: 'completed');
    await _repository.updateStatus(id, TransactionStatus.completed);
    _reload(id);
  }

  Future<void> markCancelled(String id) async {
    await _requirePending(id, action: 'cancelled');
    await _repository.updateStatus(id, TransactionStatus.cancelled);
    _reload(id);
  }

  Future<void> _requirePending(String id, {required String action}) async {
    final transaction = await _repository.getTransaction(id);
    if (transaction == null) {
      throw StateError('No transaction with id "$id"');
    }
    if (transaction.status != TransactionStatus.pending) {
      throw StateError(
        'Only pending transactions can be $action. '
        '"$id" is ${transaction.status.key}.',
      );
    }
  }

  void _reload(String id) {
    if (!ref.mounted) return;
    ref.invalidate(transactionProvider(id));
    ref.invalidate(transactionListFamily);
  }
}

final transactionDocumentsProvider =
    FutureProvider.family<List<TransactionDocument>, String>(
      (ref, transactionId) =>
          ref.watch(transactionRepositoryProvider).getDocuments(transactionId),
    );
