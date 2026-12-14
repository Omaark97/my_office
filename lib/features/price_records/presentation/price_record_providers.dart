import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../transactions/domain/transaction_status.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../data/firestore_price_record_repository.dart';
import '../data/price_record_repository.dart';
import '../domain/price_record.dart';
import '../domain/price_record_choices.dart';
import '../domain/price_record_draft.dart';

final priceRecordRepositoryProvider = Provider<PriceRecordRepository>(
  (ref) => FirestorePriceRecordRepository(),
);

final priceRecordProvider = FutureProvider.family<PriceRecord?, String>(
  (ref, id) => ref.watch(priceRecordRepositoryProvider).getRecord(id),
);

final modelSuggestionsProvider = FutureProvider.autoDispose
    .family<List<String>, CarMake>(
      (ref, make) =>
          ref.watch(priceRecordRepositoryProvider).modelSuggestions(make),
    );

final priceRecordListProvider =
    AsyncNotifierProvider<PriceRecordListNotifier, List<PriceRecord>>(
      PriceRecordListNotifier.new,
    );

class PriceRecordListNotifier extends AsyncNotifier<List<PriceRecord>> {
  @override
  Future<List<PriceRecord>> build() {
    return ref.watch(priceRecordRepositoryProvider).getRecords();
  }

  PriceRecordRepository get _repository =>
      ref.read(priceRecordRepositoryProvider);

  Future<String> addRecord(
    PriceRecordDraft draft, {
    String? transactionId,
  }) async {
    final createdBy = ref.read(currentUserIdProvider);
    if (createdBy == null) {
      throw StateError('Sign in before adding a price record');
    }
    if (transactionId != null) {
      await _requireEligibleTransactionWithoutRecord(transactionId);
    }
    final id = await _repository.createRecord(
      draft.cleaned(),
      createdBy: createdBy,
      transactionId: transactionId,
    );
    _reload(id);
    return id;
  }

  Future<void> updateRecord(String id, PriceRecordDraft draft) async {
    await _repository.updateRecord(id, draft.cleaned());
    _reload(id);
  }

  Future<void> deleteRecord(String id) async {
    await _repository.deleteRecord(id);
    _reload(id);
  }

  Future<void> _requireEligibleTransactionWithoutRecord(
    String transactionId,
  ) async {
    final transaction = await ref
        .read(transactionRepositoryProvider)
        .getTransaction(transactionId);
    if (transaction == null) {
      throw StateError('No transaction with id "$transactionId"');
    }
    if (!isEligibleForPriceRecord(transaction.type)) {
      throw StateError(
        'Only private car registrations and ownership transfers '
        'get a price record',
      );
    }
    if (transaction.status != TransactionStatus.completed) {
      throw StateError('Complete the transaction before adding its price');
    }
    if (await _repository.getRecord(transactionId) != null) {
      throw StateError('This transaction already has a price record');
    }
  }

  void _reload(String id) {
    if (!ref.mounted) return;
    ref.invalidate(priceRecordProvider(id));
    ref.invalidateSelf();
  }
}
