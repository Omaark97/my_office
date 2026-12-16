import '../../transactions/domain/archive_file.dart';
import '../../transactions/domain/transaction_document.dart';
import 'standalone_document.dart';

class CategoryDocument {
  CategoryDocument.ofTransaction({
    required String this.transactionId,
    required TransactionDocument document,
    required this.clientName,
  }) : file = document,
       uploadedAt = document.uploadedAt,
       standalone = null;

  CategoryDocument.standalone(StandaloneDocument document)
    : file = document,
      transactionId = document.transactionId,
      clientName = document.clientName,
      uploadedAt = document.uploadedAt,
      standalone = document;

  final ArchiveFile file;
  final String? transactionId;
  final String clientName;
  final DateTime uploadedAt;
  final StandaloneDocument? standalone;

  bool get isStandalone => standalone != null;
}
