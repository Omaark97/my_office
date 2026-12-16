import '../features/transactions/domain/document_category.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const login = '/login';
  static const loading = '/loading';

  static const newTransaction = '/transactions/new';

  static const transactionPattern = '/transactions/:id';
  static String transaction(String id) => '/transactions/$id';

  static const editTransactionPattern = '/transactions/:id/edit';
  static String editTransaction(String id) => '/transactions/$id/edit';

  static const documentViewerPattern =
      '/transactions/:id/documents/:documentId';
  static String documentViewer(String transactionId, String documentId) =>
      '/transactions/$transactionId/documents/$documentId';

  static const officePriceRecordPattern = '/transactions/:id/price-record';
  static String officePriceRecord(String transactionId) =>
      '/transactions/$transactionId/price-record';

  static const priceRecords = '/price-records';
  static const newPriceRecord = '/price-records/new';
  static const editPriceRecordPattern = '/price-records/:id/edit';
  static String editPriceRecord(String id) => '/price-records/$id/edit';

  static const categoryDocumentsPattern = '/documents/category/:key';
  static String categoryDocuments(DocumentCategory category) =>
      '/documents/category/${category.key}';

  static const standaloneDocumentPattern = '/documents/standalone/:id';
  static String standaloneDocument(String id) => '/documents/standalone/$id';

  static const attachStandalonePattern = '/documents/standalone/:id/attach';
  static String attachStandalone(String id) =>
      '/documents/standalone/$id/attach';

  static const standaloneImagePattern = '/documents/standalone/:id/image';
  static String standaloneImage(String id) => '/documents/standalone/$id/image';
}
