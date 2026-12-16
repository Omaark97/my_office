import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/routes.dart';
import '../../../transactions/presentation/formatters.dart';
import '../../../transactions/presentation/load_error_message.dart';
import '../../../transactions/presentation/transaction_icons.dart';
import '../../domain/standalone_document.dart';
import '../category_providers.dart';
import '../document_actions.dart';
import '../widgets/archive_file_row.dart';

class StandaloneDocumentScreen extends ConsumerWidget {
  const StandaloneDocumentScreen({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(standaloneDocumentProvider(documentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Standalone Document')),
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
