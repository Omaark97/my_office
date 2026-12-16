import 'package:flutter/material.dart';

import '../../../transactions/domain/archive_file.dart';

class ArchiveFileRow extends StatelessWidget {
  const ArchiveFileRow({
    super.key,
    required this.file,
    required this.lines,
    required this.onTap,
    required this.onShare,
  });

  final ArchiveFile file;
  final List<String> lines;
  final VoidCallback onTap;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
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
                file.isPdf ? Icons.picture_as_pdf : Icons.image,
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
                    file.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final line in lines) ...[
                    const SizedBox(height: 2),
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.ios_share, color: Colors.grey.shade600),
              tooltip: 'Share / Print ${file.name}',
              onPressed: onShare,
            ),
          ],
        ),
      ),
    );
  }
}
