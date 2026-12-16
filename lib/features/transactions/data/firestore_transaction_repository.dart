import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;

import '../domain/new_document.dart';
import '../domain/transaction.dart';
import '../domain/transaction_document.dart';
import '../domain/transaction_document_page.dart';
import '../domain/archive_file.dart';
import '../domain/client_name_words.dart';
import '../domain/document_category.dart';
import '../domain/transaction_draft.dart';
import '../domain/transaction_search.dart';
import '../domain/transaction_status.dart';
import 'firestore_transaction_mapping.dart';
import 'transaction_repository.dart';

class FirestoreTransactionRepository implements TransactionRepository {
  FirestoreTransactionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const _withEstimatedServerTimes = GetOptions(
    serverTimestampBehavior: ServerTimestampBehavior.estimate,
  );

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  @override
  Future<TransactionPage> searchTransactions(
    TransactionSearch search, {
    TransactionCursor? after,
  }) {
    return _guard(() async {
      var query = _searchQuery(search)
          .orderBy('dateReceived', descending: true)
          .orderBy(FieldPath.documentId, descending: true);
      if (after != null) {
        final lastSeen = await _transactions.doc(after.id).get();
        query = query.startAfterDocument(lastSeen);
      }
      final snapshot = await query
          .limit(transactionPageSize + 1)
          .get(_withEstimatedServerTimes);
      final fetched = [
        for (final doc in snapshot.docs.take(transactionPageSize))
          transactionFromFirestore(doc.id, doc.data()),
      ];
      final hasMore = snapshot.docs.length > transactionPageSize;
      return TransactionPage(
        transactions: fetched.where(search.matches).toList(),
        next: hasMore
            ? TransactionCursor(
                dateReceived: fetched.last.dateReceived,
                id: fetched.last.id,
              )
            : null,
      );
    });
  }

  Query<Map<String, dynamic>> _searchQuery(TransactionSearch search) {
    Query<Map<String, dynamic>> query = _transactions;
    final nameWord = longestSearchWord(search.nameWords);
    if (nameWord != null) {
      query = query.where('clientNameWords', arrayContains: nameWord);
    }
    if (search.type != null) {
      query = query.where('type', isEqualTo: search.type!.key);
    }
    if (search.status != null) {
      query = query.where('status', isEqualTo: search.status!.key);
    }
    final from = search.receivedFrom;
    if (from != null) {
      query = query.where(
        'dateReceived',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    final before = search.receivedBefore;
    if (before != null) {
      query = query.where(
        'dateReceived',
        isLessThan: Timestamp.fromDate(before),
      );
    }
    return query;
  }

  @override
  Future<List<TransactionDocument>> getDocuments(String transactionId) {
    return _guard(() async {
      final snapshot = await _transactions
          .doc(transactionId)
          .collection('documents')
          .orderBy('uploadedAt')
          .get(_withEstimatedServerTimes);
      return [
        for (final doc in snapshot.docs)
          documentFromFirestore(doc.id, doc.data()),
      ];
    });
  }

  @override
  Future<TransactionDocumentPage> documentsInCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  }) {
    return _guard(() async {
      var query = _firestore
          .collectionGroup('documents')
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
      final entries = [
        for (final doc in snapshot.docs.take(limit))
          TransactionDocumentEntry(
            transactionId: doc.reference.parent.parent!.id,
            document: documentFromFirestore(doc.id, doc.data()),
          ),
      ];
      return TransactionDocumentPage(
        entries: entries,
        next: snapshot.docs.length > limit
            ? DocumentCursor(
                uploadedAt: entries.last.document.uploadedAt,
                path: entries.last.path,
              )
            : null,
      );
    });
  }

  @override
  Future<Transaction?> getTransaction(String id) {
    return _guard(() async {
      final snapshot = await _transactions
          .doc(id)
          .get(_withEstimatedServerTimes);
      final data = snapshot.data();
      return data == null ? null : transactionFromFirestore(snapshot.id, data);
    });
  }

  @override
  String newDocumentId(String transactionId) {
    return _documentsOf(transactionId).doc().id;
  }

  @override
  Future<void> addDocument(
    String transactionId,
    String documentId,
    NewDocument document, {
    required String uploadedBy,
  }) {
    return _guard(
      () => _documentsOf(transactionId)
          .doc(documentId)
          .set(newDocumentToFirestore(document, uploadedBy: uploadedBy)),
    );
  }

  CollectionReference<Map<String, dynamic>> _documentsOf(String transactionId) {
    return _transactions.doc(transactionId).collection('documents');
  }

  @override
  Future<String> createTransaction(
    TransactionDraft draft, {
    required String createdBy,
  }) {
    return _guard(() async {
      final newDocument = _transactions.doc();
      await newDocument.set(
        newTransactionToFirestore(draft, createdBy: createdBy),
      );
      return newDocument.id;
    });
  }

  @override
  Future<void> updateDetails(String id, TransactionDraft draft) {
    return _guard(
      () => _transactions.doc(id).update(detailsChangeToFirestore(draft)),
    );
  }

  @override
  Future<void> updateStatus(String id, TransactionStatus status) {
    return _guard(
      () => _transactions.doc(id).update(statusChangeToFirestore(status)),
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
