import '../domain/price_record.dart';
import '../domain/price_record_choices.dart';
import '../domain/price_record_draft.dart';
import 'firestore_price_record_repository.dart';
import 'price_record_repository.dart';

class InMemoryPriceRecordRepository implements PriceRecordRepository {
  InMemoryPriceRecordRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _records = <String, PriceRecord>{};
  int _nextId = 0;

  @override
  Future<List<PriceRecord>> getRecords() async {
    final newestFirst = _records.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(newestFirst.take(priceRecordPageSize));
  }

  @override
  Future<PriceRecord?> getRecord(String id) async => _records[id];

  @override
  Future<List<String>> modelSuggestions(CarMake make) async {
    return distinctModels([
      for (final record in _records.values)
        if (record.make == make) record.model,
    ]);
  }

  @override
  Future<String> createRecord(
    PriceRecordDraft draft, {
    required String createdBy,
    String? transactionId,
  }) async {
    final id = transactionId ?? 'record-${++_nextId}';
    if (_records.containsKey(id)) {
      throw StateError('A price record already exists for "$id"');
    }
    final now = _clock().toUtc();
    _records[id] = _recordFrom(
      id,
      draft,
      source: transactionId == null
          ? PriceRecordSource.external
          : PriceRecordSource.office,
      transactionId: transactionId,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
    return id;
  }

  @override
  Future<void> updateRecord(String id, PriceRecordDraft draft) async {
    final current = _records[id];
    if (current == null) throw StateError('No price record "$id"');
    _records[id] = _recordFrom(
      id,
      draft,
      source: current.source,
      transactionId: current.transactionId,
      createdBy: current.createdBy,
      createdAt: current.createdAt,
      updatedAt: _clock().toUtc(),
    );
  }

  @override
  Future<void> deleteRecord(String id) async {
    _records.remove(id);
  }

  PriceRecord _recordFrom(
    String id,
    PriceRecordDraft draft, {
    required PriceRecordSource source,
    required String? transactionId,
    required String createdBy,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) {
    return PriceRecord(
      id: id,
      make: draft.make,
      makeOther: draft.makeOther,
      model: draft.model,
      year: draft.year,
      cylinders: draft.cylinders,
      bodyType: draft.bodyType,
      fullOption: draft.fullOption,
      registrationStatus: draft.registrationStatus,
      entryYear: draft.entryYear,
      lastRegistrationDate: draft.lastRegistrationDate,
      priceUsd: draft.priceUsd,
      dateRegistered: draft.dateRegistered,
      source: source,
      transactionId: transactionId,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
