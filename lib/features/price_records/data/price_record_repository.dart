import '../domain/price_record.dart';
import '../domain/price_record_choices.dart';
import '../domain/price_record_draft.dart';

const priceRecordPageSize = 50;

abstract class PriceRecordRepository {
  Future<List<PriceRecord>> getRecords();

  Future<PriceRecord?> getRecord(String id);

  Future<List<String>> modelSuggestions(CarMake make);

  Future<String> createRecord(
    PriceRecordDraft draft, {
    required String createdBy,
    String? transactionId,
  });

  Future<void> updateRecord(String id, PriceRecordDraft draft);

  Future<void> deleteRecord(String id);
}
