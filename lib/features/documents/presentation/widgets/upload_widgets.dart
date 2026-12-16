import 'package:flutter/material.dart';

import '../document_providers.dart';

class UploadZone extends StatelessWidget {
  const UploadZone({
    super.key,
    required this.title,
    required this.onTap,
    this.icon = Icons.file_upload_outlined,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
        child: Column(
          children: [
            Icon(icon, size: 28, color: Colors.grey.shade600),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'PDF, JPG, or PNG up to 10MB',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }
}

class UploadProgressBox extends StatelessWidget {
  const UploadProgressBox({super.key, required this.progress});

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
