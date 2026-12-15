import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../documents/presentation/document_actions.dart';
import '../../../documents/presentation/document_providers.dart';
import '../../../price_records/domain/price_record_draft.dart';
import '../../../price_records/presentation/widgets/price_record_card.dart';

import '../../domain/transaction.dart';
import '../../domain/transaction_document.dart';
import '../../domain/transaction_status.dart';
import '../formatters.dart';
import '../load_error_message.dart';
import '../transaction_status_style.dart';
import '../transaction_providers.dart';
import '../widgets/confirm_dialog.dart';

class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionAsync = ref.watch(transactionProvider(transactionId));
    final documents = ref.watch(transactionDocumentsProvider(transactionId));

    final canEdit = transactionAsync.value?.status == TransactionStatus.pending;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction Details'),
        actions: [
          if (canEdit)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.teal),
              tooltip: 'Edit',
              onPressed: () =>
                  context.push(AppRoutes.editTransaction(transactionId)),
            ),
        ],
      ),
      body: transactionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              loadErrorMessage(
                error,
                fallback: 'Could not load the transaction',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (transaction) {
          if (transaction == null) {
            return const Center(child: Text('Transaction not found'));
          }
          return _buildDetails(
            context,
            ref,
            transaction,
            documents.value ?? const [],
          );
        },
      ),
    );
  }

  Widget _buildDetails(
    BuildContext context,
    WidgetRef ref,
    Transaction transaction,
    List<TransactionDocument> documents,
  ) {
    final dateCompleted = transaction.dateCompleted;
    final uploadProgress = ref.watch(documentUploadProvider(transaction.id));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text(
                        'TRANSACTION DETAILS',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: transaction.status.badgeBackground,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        transaction.status.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: transaction.status.badgeText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  transaction.type.label,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today,
                      size: 16,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Received: ${formatDate(transaction.dateReceived)}',
                      ),
                    ),
                  ],
                ),
                if (dateCompleted != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text('Completed: ${formatDate(dateCompleted)}'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'APPLICANT',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person, color: Colors.grey),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      transaction.clientName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'DOCUMENTS',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      '${documents.length} ${documents.length == 1 ? "file" : "files"}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (documents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.folder_open,
                            size: 48,
                            color: Colors.grey.shade300,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No documents uploaded yet',
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Column(
                    children: documents.map((doc) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => openDocument(
                          context,
                          ref,
                          doc,
                          imageViewerRoute: AppRoutes.documentViewer(
                            transaction.id,
                            doc.id,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  doc.isPdf
                                      ? Icons.picture_as_pdf
                                      : Icons.image,
                                  color: Colors.teal,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      doc.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Uploaded ${formatDate(doc.uploadedAt)} • ${formatFileSize(doc.sizeBytes)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.ios_share,
                                  color: Colors.grey.shade600,
                                ),
                                tooltip: 'Share / Print ${doc.name}',
                                onPressed: () =>
                                    shareDocument(context, ref, doc),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                if (transaction.status != TransactionStatus.cancelled) ...[
                  const SizedBox(height: 8),
                  if (uploadProgress != null)
                    _UploadProgressBox(progress: uploadProgress)
                  else
                    GestureDetector(
                      onTap: () => addDocumentsTo(context, ref, transaction.id),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 24,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.file_upload_outlined,
                              size: 28,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add Supporting Documents',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'PDF, JPG, or PNG up to 10MB',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),

          if (transaction.status == TransactionStatus.completed &&
              isEligibleForPriceRecord(transaction.type)) ...[
            const SizedBox(height: 16),
            PriceRecordCard(transactionId: transaction.id),
          ],

          if (transaction.status == TransactionStatus.pending) ...[
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _confirmComplete(context, ref, transaction),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Complete Transaction',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _confirmCancel(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade800,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: const Text(
                  'Cancel Transaction',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _confirmComplete(
    BuildContext context,
    WidgetRef ref,
    Transaction transaction,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Complete this transaction?',
      message:
          "It will be marked completed with today's date and can't be "
          'changed afterwards.',
      confirmLabel: 'Complete',
      confirmColor: Colors.teal,
    );
    if (!confirmed || !context.mounted) return;
    final completed = await _saveStatusChange(
      context,
      () => ref
          .read(transactionListProvider.notifier)
          .markCompleted(transactionId),
      doneMessage: 'Transaction completed',
    );
    if (completed &&
        context.mounted &&
        isEligibleForPriceRecord(transaction.type)) {
      await context.push(AppRoutes.officePriceRecord(transactionId));
    }
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this transaction?',
      message: "It will be archived as cancelled and can't be reopened.",
      confirmLabel: 'Cancel transaction',
      confirmColor: Colors.red.shade600,
    );
    if (!confirmed || !context.mounted) return;
    await _saveStatusChange(
      context,
      () => ref
          .read(transactionListProvider.notifier)
          .markCancelled(transactionId),
      doneMessage: 'Transaction cancelled',
    );
  }

  Future<bool> _saveStatusChange(
    BuildContext context,
    Future<void> Function() change, {
    required String doneMessage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await change();
      messenger.showSnackBar(SnackBar(content: Text(doneMessage)));
      return true;
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            loadErrorMessage(
              error,
              fallback: 'Could not save the change. Please try again.',
            ),
          ),
        ),
      );
      return false;
    }
  }
}

class _UploadProgressBox extends StatelessWidget {
  const _UploadProgressBox({required this.progress});

  final UploadProgress progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.teal.shade100, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            'Uploading ${progress.current} of ${progress.total}…',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.fraction,
              minHeight: 6,
              color: Colors.teal,
              backgroundColor: Colors.teal.shade50,
            ),
          ),
        ],
      ),
    );
  }
}
