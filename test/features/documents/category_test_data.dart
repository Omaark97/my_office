import 'package:my_office/features/documents/data/in_memory_standalone_document_repository.dart';
import 'package:my_office/features/documents/domain/document_storage.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/domain/transaction.dart';
import 'package:my_office/features/transactions/domain/transaction_document.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

DateTime minute(int n) =>
    DateTime.utc(2026, 12, 1, 8).add(Duration(minutes: n));

Transaction testTransaction(
  String id,
  String clientName, {
  TransactionStatus status = TransactionStatus.pending,
}) {
  return Transaction(
    id: id,
    type: TransactionType.other,
    clientName: clientName,
    status: status,
    dateReceived: minute(0),
    createdBy: 'staff-uid',
    createdAt: minute(0),
    updatedAt: minute(0),
  );
}

TransactionDocument testTransactionDocument(
  String transactionId,
  String id,
  int uploadedMinute, {
  DocumentCategory category = DocumentCategory.policeReport,
}) {
  return TransactionDocument(
    id: id,
    name: 'Document $id',
    mimeType: 'image/jpeg',
    sizeBytes: 1200,
    category: category,
    uploadedAt: minute(uploadedMinute),
    uploadedBy: 'staff-uid',
    storagePath: transactionDocumentPath(
      transactionId: transactionId,
      documentId: id,
      extension: 'jpg',
    ),
  );
}

class CategoryTestData {
  CategoryTestData({
    List<Transaction>? transactions,
    Map<String, List<TransactionDocument>>? documents,
  }) : transactions = InMemoryTransactionRepository(
         transactions:
             transactions ??
             [
               testTransaction('tx-a', 'Test User A'),
               testTransaction(
                 'tx-b',
                 'Test User B',
                 status: TransactionStatus.completed,
               ),
               testTransaction(
                 'tx-c',
                 'Test User C',
                 status: TransactionStatus.cancelled,
               ),
             ],
         documents:
             documents ??
             {
               'tx-a': [
                 testTransactionDocument('tx-a', 'a1', 10),
                 testTransactionDocument(
                   'tx-a',
                   'a2',
                   30,
                   category: DocumentCategory.saleDeed,
                 ),
               ],
               'tx-b': [testTransactionDocument('tx-b', 'b1', 50)],
             },
       );

  final InMemoryTransactionRepository transactions;
  late final InMemoryStandaloneDocumentRepository standalone =
      InMemoryStandaloneDocumentRepository(clock: () => minute(_nextMinute));
  int _nextMinute = 0;

  Future<String> addStandalone(
    String clientName,
    int uploadedMinute, {
    DocumentCategory category = DocumentCategory.policeReport,
    String mimeType = 'image/jpeg',
  }) async {
    _nextMinute = uploadedMinute;
    final id = standalone.newId();
    await standalone.create(
      id,
      NewStandaloneDocument(
        name: 'Standalone $id',
        mimeType: mimeType,
        sizeBytes: 1200,
        storagePath: standaloneDocumentPath(
          documentId: id,
          extension: mimeType == 'application/pdf' ? 'pdf' : 'jpg',
        ),
        details: StandaloneDetails(clientName: clientName, category: category),
      ),
      uploadedBy: 'staff-uid',
    );
    return id;
  }
}
