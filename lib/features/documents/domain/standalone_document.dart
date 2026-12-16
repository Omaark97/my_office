import '../../transactions/domain/archive_file.dart';
import '../../transactions/domain/document_category.dart';
import '../../transactions/domain/map_reading.dart';
import '../../transactions/domain/transaction_draft.dart';

const maxStandaloneClientNameLength = 100;
const maxStandaloneNoteLength = 200;

class StandaloneDocument extends ArchiveFile {
  StandaloneDocument({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.category,
    required this.storagePath,
    required this.clientName,
    this.note,
    required DateTime uploadedAt,
    required this.uploadedBy,
    this.transactionId,
    DateTime? attachedAt,
    this.attachedBy,
    DateTime? correctedAt,
    this.correctedBy,
  }) : uploadedAt = uploadedAt.toUtc(),
       attachedAt = attachedAt?.toUtc(),
       correctedAt = correctedAt?.toUtc();

  @override
  final String id;
  @override
  final String name;
  @override
  final String mimeType;
  final int sizeBytes;
  final DocumentCategory category;
  @override
  final String storagePath;
  final String clientName;
  final String? note;
  final DateTime uploadedAt;
  final String uploadedBy;
  final String? transactionId;
  final DateTime? attachedAt;
  final String? attachedBy;
  final DateTime? correctedAt;
  final String? correctedBy;

  bool get isAttached => transactionId != null;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'mimeType': mimeType,
      'sizeBytes': sizeBytes,
      'category': category.key,
      'storagePath': storagePath,
      'clientName': clientName,
      'note': note,
      'uploadedAt': uploadedAt,
      'uploadedBy': uploadedBy,
      'transactionId': transactionId,
      'attachedAt': attachedAt,
      'attachedBy': attachedBy,
      'correctedAt': correctedAt,
      'correctedBy': correctedBy,
    };
  }

  factory StandaloneDocument.fromMap(String id, Map<String, dynamic> map) {
    return StandaloneDocument(
      id: id,
      name: readString(map, 'name'),
      mimeType: readString(map, 'mimeType'),
      sizeBytes: readInt(map, 'sizeBytes'),
      category: DocumentCategory.fromKey(readString(map, 'category')),
      storagePath: readString(map, 'storagePath'),
      clientName: readString(map, 'clientName'),
      note: readOptionalString(map, 'note'),
      uploadedAt: readDate(map, 'uploadedAt'),
      uploadedBy: readString(map, 'uploadedBy'),
      transactionId: readOptionalString(map, 'transactionId'),
      attachedAt: readOptionalDate(map, 'attachedAt'),
      attachedBy: readOptionalString(map, 'attachedBy'),
      correctedAt: readOptionalDate(map, 'correctedAt'),
      correctedBy: readOptionalString(map, 'correctedBy'),
    );
  }
}

class StandaloneDetails {
  const StandaloneDetails({
    required this.clientName,
    this.note,
    required this.category,
  });

  final String clientName;
  final String? note;
  final DocumentCategory category;

  StandaloneDetails cleaned() {
    final tidyNote = note?.trim();
    return StandaloneDetails(
      clientName: clientName.trim(),
      note: tidyNote == null || tidyNote.isEmpty ? null : tidyNote,
      category: category,
    );
  }
}

class NewStandaloneDocument {
  const NewStandaloneDocument({
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.storagePath,
    required this.details,
  });

  final String name;
  final String mimeType;
  final int sizeBytes;
  final String storagePath;
  final StandaloneDetails details;
}

String? validateStandaloneClientName(String? value) {
  final name = value ?? '';
  if (!isValidClientName(name)) return "Enter the client's name";
  if (name.trim().length > maxStandaloneClientNameLength) {
    return 'Use at most $maxStandaloneClientNameLength characters';
  }
  return null;
}

String? validateStandaloneNote(String? value) {
  if ((value ?? '').trim().length > maxStandaloneNoteLength) {
    return 'Use at most $maxStandaloneNoteLength characters';
  }
  return null;
}

class DocumentCursor {
  const DocumentCursor({required this.uploadedAt, required this.path});

  final DateTime uploadedAt;
  final String path;
}

class StandaloneDocumentPage {
  const StandaloneDocumentPage({required this.documents, this.next});

  final List<StandaloneDocument> documents;
  final DocumentCursor? next;
}
