import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../transactions/domain/archive_file.dart';
import '../../../transactions/presentation/transaction_providers.dart';
import '../category_providers.dart';
import '../document_actions.dart';
import '../document_error_message.dart';
import '../document_providers.dart';

class DocumentViewerScreen extends ConsumerWidget {
  const DocumentViewerScreen({
    super.key,
    required this.transactionId,
    required this.documentId,
  });

  final String transactionId;
  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(transactionDocumentsProvider(transactionId));
    return ArchiveImageViewer(
      document: documents.value?.where((d) => d.id == documentId).firstOrNull,
      isLoading: documents.isLoading,
    );
  }
}

class StandaloneImageViewerScreen extends ConsumerWidget {
  const StandaloneImageViewerScreen({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(standaloneDocumentProvider(documentId));
    return ArchiveImageViewer(
      document: document.value,
      isLoading: document.isLoading,
    );
  }
}

class ArchiveImageViewer extends ConsumerWidget {
  const ArchiveImageViewer({
    super.key,
    required this.document,
    required this.isLoading,
  });

  final ArchiveFile? document;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = this.document;
    final bytes = document == null
        ? null
        : ref.watch(documentBytesProvider(document.storagePath));

    Widget body;
    if (isLoading && document == null) {
      body = const CircularProgressIndicator(color: Colors.white);
    } else if (document == null) {
      body = const _Message('Document not found');
    } else {
      body = bytes!.when(
        loading: () => const CircularProgressIndicator(color: Colors.white),
        error: (error, stackTrace) => _Message(
          documentErrorMessage(
            error,
            fallback: 'Could not open the document. Please try again.',
          ),
        ),
        data: (imageBytes) => InteractiveViewer(
          minScale: 1,
          maxScale: 6,
          child: Image.memory(imageBytes, fit: BoxFit.contain),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          document?.name ?? 'Document',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (document != null)
            IconButton(
              icon: const Icon(Icons.ios_share),
              tooltip: 'Share / Print',
              onPressed: () => shareDocument(context, ref, document),
            ),
        ],
      ),
      body: Center(child: body),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }
}
