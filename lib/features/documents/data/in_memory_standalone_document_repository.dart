import '../../transactions/domain/archive_file.dart';
import '../../transactions/domain/document_category.dart';
import '../domain/standalone_document.dart';
import 'standalone_document_repository.dart';

class InMemoryStandaloneDocumentRepository
    implements StandaloneDocumentRepository {
  InMemoryStandaloneDocumentRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _documents = <String, StandaloneDocument>{};
  int _ids = 0;

  @override
  String newId() {
    _ids++;
    return 'standalone-${_ids.toString().padLeft(3, '0')}';
  }

  @override
  Future<void> create(
    String id,
    NewStandaloneDocument document, {
    required String uploadedBy,
  }) async {
    if (_documents.containsKey(id)) {
      throw StateError('Standalone document "$id" already exists');
    }
    final details = document.details;
    _documents[id] = StandaloneDocument(
      id: id,
      name: document.name,
      mimeType: document.mimeType,
      sizeBytes: document.sizeBytes,
      category: details.category,
      storagePath: document.storagePath,
      clientName: details.clientName,
      note: details.note,
      uploadedAt: _clock(),
      uploadedBy: uploadedBy,
    );
  }

  @override
  Future<StandaloneDocument?> get(String id) async => _documents[id];

  @override
  Future<StandaloneDocumentPage> byCategory(
    DocumentCategory category, {
    required int limit,
    DocumentCursor? after,
  }) async {
    final matching =
        _documents.values.where((d) => d.category == category).toList()
          ..sort(_newestFirst);
    final start = after == null
        ? 0
        : matching.indexWhere((d) => _pathOf(d) == after.path) + 1;
    final remaining = matching.sublist(start);
    final page = remaining.take(limit).toList();
    return StandaloneDocumentPage(
      documents: page,
      next: remaining.length > limit
          ? DocumentCursor(
              uploadedAt: page.last.uploadedAt,
              path: _pathOf(page.last),
            )
          : null,
    );
  }

  @override
  Future<List<StandaloneDocument>> attachedTo(String transactionId) async {
    return _documents.values
        .where((d) => d.transactionId == transactionId)
        .toList()
      ..sort((a, b) => a.uploadedAt.compareTo(b.uploadedAt));
  }

  @override
  Future<void> correct(
    String id,
    StandaloneDetails details, {
    required String correctedBy,
  }) async {
    final current = _require(id);
    _documents[id] = _copy(
      current,
      clientName: details.clientName,
      note: details.note,
      category: details.category,
      correctedAt: _clock(),
      correctedBy: correctedBy,
    );
  }

  @override
  Future<void> attach(
    String id, {
    required String transactionId,
    required String attachedBy,
  }) async {
    final current = _require(id);
    if (current.isAttached) {
      throw StateError('Standalone document "$id" is already attached');
    }
    _documents[id] = _copy(
      current,
      transactionId: transactionId,
      attachedAt: _clock(),
      attachedBy: attachedBy,
    );
  }

  StandaloneDocument _require(String id) {
    final document = _documents[id];
    if (document == null) throw StateError('No standalone document "$id"');
    return document;
  }

  static String _pathOf(StandaloneDocument document) =>
      '$standaloneCollection/${document.id}';

  static int _newestFirst(StandaloneDocument a, StandaloneDocument b) {
    final byDate = b.uploadedAt.compareTo(a.uploadedAt);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  }

  static StandaloneDocument _copy(
    StandaloneDocument current, {
    String? clientName,
    String? note,
    DocumentCategory? category,
    DateTime? correctedAt,
    String? correctedBy,
    String? transactionId,
    DateTime? attachedAt,
    String? attachedBy,
  }) {
    final corrected = correctedAt != null;
    return StandaloneDocument(
      id: current.id,
      name: current.name,
      mimeType: current.mimeType,
      sizeBytes: current.sizeBytes,
      category: category ?? current.category,
      storagePath: current.storagePath,
      clientName: clientName ?? current.clientName,
      note: corrected ? note : current.note,
      uploadedAt: current.uploadedAt,
      uploadedBy: current.uploadedBy,
      transactionId: transactionId ?? current.transactionId,
      attachedAt: attachedAt ?? current.attachedAt,
      attachedBy: attachedBy ?? current.attachedBy,
      correctedAt: correctedAt ?? current.correctedAt,
      correctedBy: correctedBy ?? current.correctedBy,
    );
  }
}
