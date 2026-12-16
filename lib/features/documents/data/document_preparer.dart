import 'dart:io';
import 'dart:typed_data';

import '../../transactions/domain/document_category.dart';
import '../domain/document_files.dart';
import 'image_compressor.dart';

class PreparedDocument {
  const PreparedDocument({
    required this.name,
    required this.mimeType,
    required this.extension,
    required this.bytes,
  });

  final String name;
  final String mimeType;
  final String extension;
  final Uint8List bytes;
}

class DocumentPreparer {
  const DocumentPreparer(this._compressor);

  final ImageCompressor _compressor;

  Future<List<PreparedDocument>> prepareAll(
    List<PickedDocumentFile> files,
    DocumentCategory category,
    DateTime pickedAt,
  ) async {
    final total = files.length;
    return [
      for (var index = 0; index < total; index++)
        await prepare(
          files[index],
          category,
          pickedAt,
          pageNumber: total > 1 ? index + 1 : null,
        ),
    ];
  }

  Future<PreparedDocument> prepare(
    PickedDocumentFile file,
    DocumentCategory category,
    DateTime pickedAt, {
    int? pageNumber,
  }) async {
    switch (file.kind) {
      case PickedFileKind.unsupported:
        throw UnsupportedDocumentException(file.name);
      case PickedFileKind.pdf:
        final bytes = await File(file.path).readAsBytes();
        if (!looksLikePdf(bytes)) {
          throw UnsupportedDocumentException(file.name);
        }
        return _checked(
          PreparedDocument(
            name: pdfDocumentName(file.name),
            mimeType: pdfMimeType,
            extension: 'pdf',
            bytes: bytes,
          ),
        );
      case PickedFileKind.image:
        final bytes = await _compressor.toArchiveJpeg(file.path);
        if (!looksLikeJpeg(bytes)) {
          throw NotAJpegException(file.name);
        }
        return _checked(
          PreparedDocument(
            name: photoDocumentName(category, pickedAt, pageNumber: pageNumber),
            mimeType: jpegMimeType,
            extension: 'jpg',
            bytes: bytes,
          ),
        );
    }
  }

  PreparedDocument _checked(PreparedDocument document) {
    if (document.bytes.length > maxDocumentBytes) {
      throw DocumentTooLargeException(document.name, document.bytes.length);
    }
    return document;
  }
}
