import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/price_record.dart';
import '../domain/price_record_choices.dart';
import '../domain/price_record_draft.dart';

PriceRecord priceRecordFromFirestore(String id, Map<String, dynamic> data) {
  return PriceRecord.fromMap(
    id,
    data.map(
      (field, value) =>
          MapEntry(field, value is Timestamp ? value.toDate().toUtc() : value),
    ),
  );
}

Map<String, dynamic> newPriceRecordToFirestore(
  PriceRecordDraft draft, {
  required String createdBy,
  String? transactionId,
}) {
  return {
    ..._detailsOf(draft),
    'source': transactionId == null
        ? PriceRecordSource.external.key
        : PriceRecordSource.office.key,
    'transactionId': transactionId,
    'createdBy': createdBy,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

Map<String, dynamic> priceRecordChangeToFirestore(PriceRecordDraft draft) {
  return {..._detailsOf(draft), 'updatedAt': FieldValue.serverTimestamp()};
}

Map<String, dynamic> _detailsOf(PriceRecordDraft draft) {
  final makeOther = draft.makeOther;
  final lastRegistration = draft.lastRegistrationDate;
  return {
    'make': draft.make.key,
    'makeOther': makeOther,
    'makeOtherKey': makeOther == null ? null : carTextKey(makeOther),
    'model': draft.model,
    'modelKey': carTextKey(draft.model),
    'year': draft.year,
    'cylinders': draft.cylinders.key,
    'bodyType': draft.bodyType.key,
    'fullOption': draft.fullOption,
    'registrationStatus': draft.registrationStatus.key,
    'entryYear': draft.entryYear,
    'lastRegistrationDate': lastRegistration == null
        ? null
        : Timestamp.fromDate(lastRegistration),
    'priceUsd': draft.priceUsd,
    'dateRegistered': Timestamp.fromDate(draft.dateRegistered),
  };
}
