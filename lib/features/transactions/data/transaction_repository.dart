import '../domain/archive_file.dart';
import '../domain/document_category.dart';
import '../domain/new_document.dart';
import '../domain/transaction.dart';
import '../domain/transaction_document.dart';
import '../domain/transaction_document_page.dart';
import '../domain/transaction_draft.dart';
import '../domain/transaction_search.dart';
import '../domain/transaction_status.dart';

const transactionPageSize = 50;

abstract class TransactionRepository {
  Future<TransactionPage> searchTransactions(
    TransactionSearch search, {
    TransactionCursor? after,
  });

  Future<Transaction?> getTransaction(String id);

  Future<List<TransactionDocument>> getDocuments(String transactionId);

  Future<TransactionDocumentPage> documentsInCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  });

  String newDocumentId(String transactionId);

  Future<void> addDocument(
    String transactionId,
    String documentId,
    NewDocument document, {
    required String uploadedBy,
  });

  Future<String> createTransaction(
    TransactionDraft draft, {
    required String createdBy,
  });

  Future<void> updateDetails(String id, TransactionDraft draft);

  Future<void> updateStatus(String id, TransactionStatus status);
}
