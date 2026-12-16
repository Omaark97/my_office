import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/widgets/connection_notice.dart';
import '../../../transactions/domain/transaction.dart';
import '../../../transactions/presentation/formatters.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../../transactions/presentation/transaction_icons.dart';
import '../../../transactions/presentation/transaction_providers.dart';
import '../../../transactions/presentation/transaction_status_style.dart';
import '../../../transactions/presentation/widgets/confirm_dialog.dart';
import '../../domain/standalone_document.dart';
import '../category_providers.dart';
import '../document_actions.dart';
import '../standalone_actions.dart';
import '../widgets/archive_file_row.dart';
import '../widgets/standalone_details_sheet.dart';

class StandaloneDocumentScreen extends ConsumerWidget {
  const StandaloneDocumentScreen({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(standaloneDocumentProvider(documentId));

    final loaded = document.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Standalone Document'),
        actions: [
          if (loaded != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.teal),
              tooltip: 'Edit details',
              onPressed: () => _editDetails(context, ref, loaded),
            ),
        ],
      ),
      body: document.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              loadErrorMessage(error, fallback: 'Could not load the document'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (document) => document == null
            ? const Center(child: Text('Document not found'))
            : _StandaloneDetails(document: document),
      ),
    );
  }
}

class _StandaloneDetails extends ConsumerWidget {
  const _StandaloneDetails({required this.document});

  final StandaloneDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = document.note;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StandaloneSection(
          title: 'DOCUMENT',
          children: [
            ArchiveFileRow(
              file: document,
              lines: [
                'Uploaded ${formatDate(document.uploadedAt)} • '
                    '${formatFileSize(document.sizeBytes)}',
              ],
              onTap: () => openDocument(
                context,
                ref,
                document,
                imageViewerRoute: AppRoutes.standaloneImage(document.id),
              ),
              onShare: () => shareDocument(context, ref, document),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StandaloneSection(
          title: 'CLIENT',
          children: [
            _InfoRow(
              icon: Icons.person_outline,
              label: 'Client name',
              value: document.clientName,
            ),
            if (note != null)
              _InfoRow(icon: Icons.notes, label: 'Note', value: note),
            _InfoRow(
              icon: document.category.icon,
              label: 'Category',
              value: document.category.label,
            ),
          ],
        ),
        const SizedBox(height: 16),
        StandaloneSection(
          title: 'TRANSACTION',
          children: [
            if (document.transactionId case final transactionId?)
              _AttachedTransaction(
                transactionId: transactionId,
                attachedAt: document.attachedAt,
              )
            else ...[
              Text(
                'Not attached to a transaction',
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _attach(context, ref, document),
                  icon: const Icon(Icons.link, color: Colors.teal),
                  label: const Text('Attach to transaction'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(color: Colors.teal.shade100),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class StandaloneSection extends StatelessWidget {
  const StandaloneSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _editDetails(
  BuildContext context,
  WidgetRef ref,
  StandaloneDocument document,
) async {
  final details = await showStandaloneDetailsSheet(
    context,
    title: 'EDIT DETAILS',
    saveLabel: 'Save changes',
    canChangeCategory: true,
    initial: StandaloneDetails(
      clientName: document.clientName,
      note: document.note,
      category: document.category,
    ),
  );
  if (details == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final actions = ref.read(standaloneActionsProvider);
    await withConnectionNotice(
      messenger,
      () => actions.correct(document.id, details),
    );
    messenger.showSnackBar(const SnackBar(content: Text('Details saved')));
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          loadErrorMessage(
            error,
            fallback: 'Could not save the details. Please try again.',
          ),
        ),
      ),
    );
  }
}

Future<void> _attach(
  BuildContext context,
  WidgetRef ref,
  StandaloneDocument document,
) async {
  ref.read(transactionSearchFamily(TransactionListScope.attachPicker).notifier)
    ..clear()
    ..setClientName(document.clientName);
  final transaction = await context.push<Transaction>(
    AppRoutes.attachStandalone(document.id),
  );
  if (transaction == null || !context.mounted) return;

  final confirmed = await showConfirmDialog(
    context,
    title: 'Attach to this transaction?',
    message:
        'Document client: ${document.clientName}\n'
        'Transaction client: ${transaction.clientName}\n\n'
        'The document will also show on that transaction. '
        "This can't be undone.",
    confirmLabel: 'Attach',
    confirmColor: Colors.teal,
  );
  if (!confirmed || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final actions = ref.read(standaloneActionsProvider);
    await withConnectionNotice(
      messenger,
      () => actions.attach(document.id, transaction.id),
    );
    messenger.showSnackBar(const SnackBar(content: Text('Document attached')));
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          loadErrorMessage(
            error,
            fallback: 'Could not attach the document. Please try again.',
          ),
        ),
      ),
    );
  }
}

class _AttachedTransaction extends ConsumerWidget {
  const _AttachedTransaction({
    required this.transactionId,
    required this.attachedAt,
  });

  final String transactionId;
  final DateTime? attachedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaction = ref.watch(transactionProvider(transactionId)).value;
    final attachedOn = attachedAt;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push(AppRoutes.transaction(transactionId)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              transaction?.type.icon ?? Icons.link,
              size: 20,
              color: Colors.teal,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction?.clientName ?? 'Attached transaction',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (transaction != null) statusLine(transaction),
                      if (attachedOn != null)
                        'Attached ${formatDate(attachedOn)}',
                    ].join(' • '),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
