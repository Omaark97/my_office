import 'package:cloud_firestore/cloud_firestore.dart';

import '../../transactions/domain/client_name_search_key.dart';
import '../../transactions/domain/client_name_words.dart';
import '../domain/standalone_document.dart';

StandaloneDocument standaloneFromFirestore(
  String id,
  Map<String, dynamic> data,
) {
  return StandaloneDocument.fromMap(
    id,
    data.map(
      (field, value) =>
          MapEntry(field, value is Timestamp ? value.toDate().toUtc() : value),
    ),
  );
}

Map<String, dynamic> newStandaloneToFirestore(
  NewStandaloneDocument document, {
  required String uploadedBy,
}) {
  return {
    'name': document.name,
    'mimeType': document.mimeType,
    'sizeBytes': document.sizeBytes,
    'storagePath': document.storagePath,
    ..._detailsOf(document.details),
    'uploadedAt': FieldValue.serverTimestamp(),
    'uploadedBy': uploadedBy,
    'transactionId': null,
    'attachedAt': null,
    'attachedBy': null,
    'correctedAt': null,
    'correctedBy': null,
  };
}

Map<String, dynamic> standaloneCorrectionToFirestore(
  StandaloneDetails details, {
  required String correctedBy,
}) {
  return {
    ..._detailsOf(details),
    'correctedAt': FieldValue.serverTimestamp(),
    'correctedBy': correctedBy,
  };
}

Map<String, dynamic> standaloneAttachToFirestore({
  required String transactionId,
  required String attachedBy,
}) {
  return {
    'transactionId': transactionId,
    'attachedAt': FieldValue.serverTimestamp(),
    'attachedBy': attachedBy,
  };
}

Map<String, dynamic> _detailsOf(StandaloneDetails details) {
  return {
    'category': details.category.key,
    'clientName': details.clientName,
    'clientNameLower': clientNameSearchKey(details.clientName),
    'clientNameWords': clientNameWords(details.clientName),
    'note': details.note,
  };
}
