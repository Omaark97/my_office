import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../transactions/domain/document_category.dart';
import '../../../transactions/presentation/formatters.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../domain/category_document.dart';
import '../category_providers.dart';
import '../document_actions.dart';
import '../standalone_upload_provider.dart';
import '../widgets/archive_file_row.dart';
import '../widgets/upload_widgets.dart';

class CategoryDocumentsScreen extends ConsumerWidget {
  const CategoryDocumentsScreen({super.key, required this.category});

  final DocumentCategory category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(categoryDocumentsProvider(category));
    final uploadProgress = ref.watch(standaloneUploadProvider(category));

    return Scaffold(
      appBar: AppBar(title: Text(category.label)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: uploadProgress != null
                  ? UploadProgressBox(progress: uploadProgress)
                  : UploadZone(
                      title: 'Scan / Add',
                      icon: Icons.document_scanner_outlined,
                      onTap: () =>
                          addStandaloneDocuments(context, ref, category),
                    ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: documents.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        loadErrorMessage(
                          error,
                          fallback: 'Could not load the documents',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  data: (results) => results.documents.isEmpty
                      ? Center(
                          child: Text(
                            'No ${category.label} yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          itemCount:
                              results.documents.length +
                              (results.hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == results.documents.length) {
                              return _LoadMoreRow(
                                category: category,
                                results: results,
                              );
                            }
                            return _CategoryRow(
                              entry: results.documents[index],
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends ConsumerWidget {
  const _CategoryRow({required this.entry});

  final CategoryDocument entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standalone = entry.standalone;
    final source = standalone == null
        ? 'Transaction'
        : (standalone.isAttached ? 'Standalone • Attached' : 'Standalone');
    return ArchiveFileRow(
      file: entry.file,
      lines: ['${entry.clientName} • ${formatDate(entry.uploadedAt)}', source],
      onTap: () {
        if (standalone != null) {
          context.push(AppRoutes.standaloneDocument(standalone.id));
          return;
        }
        openDocument(
          context,
          ref,
          entry.file,
          imageViewerRoute: AppRoutes.documentViewer(
            entry.transactionId!,
            entry.file.id,
          ),
        );
      },
      onShare: () => shareDocument(context, ref, entry.file),
    );
  }
}

class _LoadMoreRow extends ConsumerWidget {
  const _LoadMoreRow({required this.category, required this.results});

  final DocumentCategory category;
  final CategoryResults results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: results.isLoadingMore
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (results.loadMoreFailed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Could not load more documents',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                  TextButton(
                    onPressed: () => ref
                        .read(categoryDocumentsProvider(category).notifier)
                        .loadMore(),
                    style: TextButton.styleFrom(foregroundColor: Colors.teal),
                    child: Text(
                      results.loadMoreFailed ? 'Try again' : 'Load more',
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
