import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../transactions/domain/document_category.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../domain/document_files.dart';
import '../domain/document_storage.dart';
import '../domain/standalone_document.dart';
import 'category_providers.dart';
import 'document_providers.dart';

final standaloneUploadProvider =
    NotifierProvider.family<
      StandaloneUploadNotifier,
      UploadProgress?,
      DocumentCategory
    >(StandaloneUploadNotifier.new);

class StandaloneUploadNotifier extends Notifier<UploadProgress?> {
  StandaloneUploadNotifier(this.category);

  final DocumentCategory category;

  @override
  UploadProgress? build() => null;

  Future<int> upload(
    List<PickedDocumentFile> files, {
    required String clientName,
    String? note,
  }) async {
    if (files.isEmpty) return 0;
    if (state != null) throw StateError('An upload is already running');
    if (validateStandaloneClientName(clientName) != null ||
        validateStandaloneNote(note) != null) {
      throw ArgumentError('Check the client name and note');
    }
    final uploadedBy = ref.read(currentUserIdProvider);
    if (uploadedBy == null) {
      throw StateError('Sign in before adding documents');
    }
    final details = StandaloneDetails(
      clientName: clientName,
      note: note,
      category: category,
    ).cleaned();
    final pickedAt = ref.read(clockProvider)();
    final total = files.length;
    state = UploadProgress(current: 1, total: total, fraction: 0);
    try {
      final prepared = await ref
          .read(documentPreparerProvider)
          .prepareAll(files, category, pickedAt);
      final repository = ref.read(standaloneDocumentRepositoryProvider);
      final storage = ref.read(documentStorageProvider);
      for (var index = 0; index < total; index++) {
        final document = prepared[index];
        final documentId = repository.newId();
        final stored = await storage.upload(
          storagePath: standaloneDocumentPath(
            documentId: documentId,
            extension: document.extension,
          ),
          bytes: document.bytes,
          contentType: document.mimeType,
          onProgress: (sent) {
            if (!ref.mounted) return;
            state = UploadProgress(
              current: index + 1,
              total: total,
              fraction: (index + sent) / total,
            );
          },
        );
        await repository.create(
          documentId,
          NewStandaloneDocument(
            name: document.name,
            mimeType: document.mimeType,
            sizeBytes: stored.sizeBytes,
            storagePath: stored.storagePath,
            details: details,
          ),
          uploadedBy: uploadedBy,
        );
      }
      return total;
    } finally {
      if (ref.mounted) {
        state = null;
        ref.invalidate(categoryDocumentsProvider(category));
      }
    }
  }
}
