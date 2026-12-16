import 'package:cloud_firestore/cloud_firestore.dart';

import '../../transactions/domain/archive_file.dart';
import '../../transactions/data/firestore_transaction_mapping.dart';
import '../../transactions/domain/document_category.dart';
import '../domain/standalone_document.dart';
import 'firestore_standalone_mapping.dart';
import 'standalone_document_repository.dart';

class FirestoreStandaloneDocumentRepository
    implements StandaloneDocumentRepository {
  FirestoreStandaloneDocumentRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const _withEstimatedServerTimes = GetOptions(
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  CollectionReference<Map<String, dynamic>> get _documents =>
      _firestore.collection(standaloneCollection);

  @override
  String newId() => _documents.doc().id;

  @override
  Future<void> create(
    String id,
    NewStandaloneDocument document, {
    required String uploadedBy,
  }) {
    return _guard(
      () => _documents
          .doc(id)
          .set(newStandaloneToFirestore(document, uploadedBy: uploadedBy)),
    );
  }

  @override
  Future<StandaloneDocument?> get(String id) {
    return _guard(() async {
      final snapshot = await _documents.doc(id).get(_withEstimatedServerTimes);
      final data = snapshot.data();
      return data == null ? null : standaloneFromFirestore(snapshot.id, data);
    });
  }

  @override
  Future<StandaloneDocumentPage> byCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  }) {
    return _guard(() async {
      var query = _documents
          .where('category', isEqualTo: category.key)
          .orderBy('uploadedAt', descending: true);
      if (after != null) {
        query = query.startAfterDocument(
          await _firestore.doc(after.path).get(),
        );
      }
      final snapshot = await query
          .limit(limit + 1)
          .get(_withEstimatedServerTimes);
      final page = snapshot.docs.take(limit).toList();
      final documents = [
        for (final doc in page) standaloneFromFirestore(doc.id, doc.data()),
      ];
      return StandaloneDocumentPage(
        documents: documents,
        next: snapshot.docs.length > limit
            ? DocumentCursor(
                uploadedAt: documents.last.uploadedAt,
                path: page.last.reference.path,
              )
            : null,
      );
    });
  }

  @override
  Future<List<StandaloneDocument>> attachedTo(String transactionId) {
    return _guard(() async {
      final snapshot = await _documents
          .where('transactionId', isEqualTo: transactionId)
          .get(_withEstimatedServerTimes);
      return [
        for (final doc in snapshot.docs)
          standaloneFromFirestore(doc.id, doc.data()),
      ]..sort((a, b) => a.uploadedAt.compareTo(b.uploadedAt));
    });
  }

  @override
  Future<void> correct(
    String id,
    StandaloneDetails details, {
    required String correctedBy,
  }) {
    return _guard(
      () => _documents
          .doc(id)
          .update(
            standaloneCorrectionToFirestore(details, correctedBy: correctedBy),
          ),
    );
  }

  @override
  Future<void> attach(
    String id, {
    required String transactionId,
    required String attachedBy,
  }) {
    return _guard(
      () => _documents
          .doc(id)
          .update(
            standaloneAttachToFirestore(
              transactionId: transactionId,
              attachedBy: attachedBy,
            ),
          ),
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (error) {
      throw repositoryErrorFrom(error);
    }
  }
}
