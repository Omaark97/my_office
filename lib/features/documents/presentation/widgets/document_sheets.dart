import 'package:flutter/material.dart';

import '../../../../app/widgets/option_sheet.dart';
import '../../../transactions/domain/document_category.dart';
import '../../../transactions/presentation/transaction_icons.dart';

enum DocumentSource { scan, camera, photos, pdf }

Future<DocumentSource?> showDocumentSourceSheet(BuildContext context) {
  return showOptionSheet<DocumentSource>(
    context,
    title: 'ADD DOCUMENTS',
    options: const [
      SheetOption(
        DocumentSource.scan,
        'Scan document',
        icon: Icons.document_scanner_outlined,
      ),
      SheetOption(
        DocumentSource.camera,
        'Take photo',
        icon: Icons.photo_camera_outlined,
      ),
      SheetOption(
        DocumentSource.photos,
        'Choose photos',
        icon: Icons.photo_library_outlined,
      ),
      SheetOption(
        DocumentSource.pdf,
        'Choose PDF',
        icon: Icons.picture_as_pdf_outlined,
      ),
    ],
  );
}

Future<DocumentCategory?> showDocumentCategorySheet(BuildContext context) {
  return showOptionSheet<DocumentCategory>(
    context,
    title: 'DOCUMENT CATEGORY',
    options: [
      for (final category in DocumentCategory.values)
        SheetOption(category, category.label, icon: category.icon),
    ],
  );
}
