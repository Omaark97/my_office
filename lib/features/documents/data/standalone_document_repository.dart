import '../../transactions/domain/archive_file.dart';
import '../../transactions/domain/document_category.dart';
import '../domain/standalone_document.dart';

const standaloneCollection = 'standaloneDocuments';

abstract class StandaloneDocumentRepository {
  String newId();

  Future<void> create(
    String id,
    NewStandaloneDocument document, {
    required String uploadedBy,
  });

  Future<StandaloneDocument?> get(String id);

  Future<StandaloneDocumentPage> byCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  });

  Future<List<StandaloneDocument>> attachedTo(String transactionId);

  Future<void> correct(
    String id,
    StandaloneDetails details, {
    required String correctedBy,
  });

  Future<void> attach(
    String id, {
    required String transactionId,
    required String attachedBy,
  });
}
