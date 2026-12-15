abstract class ArchiveFile {
  String get id;
  String get name;
  String get mimeType;
  String get storagePath;

  bool get isPdf => mimeType == 'application/pdf';
}
