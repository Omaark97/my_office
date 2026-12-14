import 'package:cloud_firestore/cloud_firestore.dart';

import '../../transactions/data/firestore_transaction_mapping.dart';
import '../domain/price_record.dart';
import '../domain/price_record_choices.dart';
import '../domain/price_record_draft.dart';
import 'firestore_price_record_mapping.dart';
import 'price_record_repository.dart';

class FirestorePriceRecordRepository implements PriceRecordRepository {
  FirestorePriceRecordRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const _suggestionSampleSize = 200;
  static const _withEstimatedServerTimes = GetOptions(
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection('priceRecords');

  @override
  Future<List<PriceRecord>> getRecords() {
    return _guard(() async {
      final snapshot = await _records
          .orderBy('createdAt', descending: true)
          .limit(priceRecordPageSize)
          .get(_withEstimatedServerTimes);
      return [
        for (final doc in snapshot.docs)
          priceRecordFromFirestore(doc.id, doc.data()),
      ];
    });
  }

  @override
  Future<PriceRecord?> getRecord(String id) {
    return _guard(() async {
      final snapshot = await _records.doc(id).get(_withEstimatedServerTimes);
      final data = snapshot.data();
      return data == null ? null : priceRecordFromFirestore(snapshot.id, data);
    });
  }

  @override
  Future<List<String>> modelSuggestions(CarMake make) {
    return _guard(() async {
      final snapshot = await _records
          .where('make', isEqualTo: make.key)
          .limit(_suggestionSampleSize)
          .get();
      return distinctModels([
        for (final doc in snapshot.docs)
          if (doc.data()['model'] is String) doc.data()['model'] as String,
      ]);
    });
  }

  @override
  Future<String> createRecord(
    PriceRecordDraft draft, {
    required String createdBy,
    String? transactionId,
  }) {
    return _guard(() async {
      final document = transactionId == null
          ? _records.doc()
          : _records.doc(transactionId);
      await document.set(
        newPriceRecordToFirestore(
          draft,
          createdBy: createdBy,
          transactionId: transactionId,
        ),
      );
      return document.id;
    });
  }

  @override
  Future<void> updateRecord(String id, PriceRecordDraft draft) {
    return _guard(
      () => _records.doc(id).update(priceRecordChangeToFirestore(draft)),
    );
  }

  @override
  Future<void> deleteRecord(String id) {
    return _guard(() => _records.doc(id).delete());
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (error) {
      throw repositoryErrorFrom(error);
    }
  }
}

List<String> distinctModels(List<String> models) {
  final byKey = <String, String>{};
  for (final model in models) {
    byKey.putIfAbsent(carTextKey(model), () => tidyCarText(model));
  }
  return byKey.values.toList()..sort();
}
