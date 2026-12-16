import 'archive_file.dart';
import 'transaction_document.dart';

class TransactionDocumentEntry {
  const TransactionDocumentEntry({
    required this.transactionId,
    required this.document,
  });

  final String transactionId;
  final TransactionDocument document;

  String get path => 'transactions/$transactionId/documents/${document.id}';
}

class TransactionDocumentPage {
  const TransactionDocumentPage({required this.entries, this.next});

  final List<TransactionDocumentEntry> entries;
  final DocumentCursor? next;
}
