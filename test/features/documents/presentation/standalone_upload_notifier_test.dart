import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/documents/data/in_memory_standalone_document_repository.dart';
import 'package:my_office/features/documents/domain/document_files.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/documents/presentation/document_providers.dart';
import 'package:my_office/features/documents/presentation/standalone_upload_provider.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../document_fakes.dart';

void main() {
  final pickedAt = DateTime(2026, 12, 15, 10, 30);

  late Directory tempDir;
  late InMemoryStandaloneDocumentRepository repository;
  late FakeDocumentStorage storage;
  late FakeImageCompressor compressor;
  late ProviderContainer container;

  ProviderContainer containerFor({String? signedInUid = 'staff-uid'}) {
    return ProviderContainer.test(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(
          InMemoryTransactionRepository(),
        ),
        standaloneDocumentRepositoryProvider.overrideWithValue(repository),
        documentStorageProvider.overrideWithValue(storage),
        imageCompressorProvider.overrideWithValue(compressor),
        currentUserIdProvider.overrideWithValue(signedInUid),
        clockProvider.overrideWithValue(() => pickedAt),
      ],
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('my_office_standalone_');
    repository = InMemoryStandaloneDocumentRepository(clock: () => pickedAt);
    storage = FakeDocumentStorage();
    compressor = FakeImageCompressor();
    container = containerFor();
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  StandaloneUploadNotifier uploader() => container.read(
    standaloneUploadProvider(DocumentCategory.policeReport).notifier,
  );

  PickedDocumentFile photo(String name) =>
      PickedDocumentFile(path: '/photos/$name', name: name);

  Future<List<dynamic>> saved() async => (await repository.byCategory(
    DocumentCategory.policeReport,
    limit: 50,
  )).documents;

  test(
    'a photo is compressed, stored in the standalone folder and recorded',
    () async {
      final added = await uploader().upload(
        [photo('IMG_0001.JPG')],
        clientName: '  Test User 1 ',
        note: ' Front page ',
      );

      expect(added, 1);
      expect(compressor.compressedPaths, ['/photos/IMG_0001.JPG']);
      final upload = storage.uploads.single;
      expect(upload.contentType, 'image/jpeg');
      expect(upload.path, startsWith('standaloneDocuments/'));
      expect(upload.path, endsWith('.jpg'));

      final document = (await saved()).single;
      expect(document.clientName, 'Test User 1');
      expect(document.note, 'Front page');
      expect(document.category, DocumentCategory.policeReport);
      expect(document.storagePath, upload.path);
      expect(document.uploadedBy, 'staff-uid');
      expect(document.isAttached, isFalse);
      expect(document.name, startsWith('Police Reports 2026-12-15 10.30'));
    },
  );

  test(
    'each page becomes its own numbered document with the same name and note',
    () async {
      await uploader().upload(
        [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')],
        clientName: 'Test User 1',
        note: 'Contract',
      );

      final documents = await saved();
      expect(documents, hasLength(3));
      expect(storage.uploads.map((u) => u.path).toSet(), hasLength(3));
      expect(documents.map((d) => d.clientName).toSet(), {'Test User 1'});
      expect(documents.map((d) => d.note).toSet(), {'Contract'});
      expect(
        documents.map((d) => d.name as String),
        containsAll([contains('(1)'), contains('(2)'), contains('(3)')]),
      );
    },
  );

  test('a PDF is stored as it is', () async {
    final file = await File(
      '${tempDir.path}/scan.pdf',
    ).writeAsBytes(fakePdfBytes);

    await uploader().upload([
      PickedDocumentFile(path: file.path, name: 'scan.pdf'),
    ], clientName: 'Test User 1');

    expect(storage.uploads.single.contentType, 'application/pdf');
    expect(storage.uploads.single.path, endsWith('.pdf'));
    expect((await saved()).single.note, isNull);
  });

  test(
    'refuses a missing client name or a long note before uploading',
    () async {
      await expectLater(
        uploader().upload([photo('a.jpg')], clientName: '  '),
        throwsArgumentError,
      );
      await expectLater(
        uploader().upload(
          [photo('a.jpg')],
          clientName: 'Test User 1',
          note: 'n' * 201,
        ),
        throwsArgumentError,
      );
      expect(storage.uploads, isEmpty);
    },
  );

  test('refuses when nobody is signed in', () async {
    container = containerFor(signedInUid: null);

    await expectLater(
      uploader().upload([photo('a.jpg')], clientName: 'Test User 1'),
      throwsStateError,
    );
    expect(storage.uploads, isEmpty);
  });

  test('progress is cleared after a failed upload', () async {
    storage.failUploadsWith = StateError('offline');

    await expectLater(
      uploader().upload([photo('a.jpg')], clientName: 'Test User 1'),
      throwsStateError,
    );

    expect(
      container.read(standaloneUploadProvider(DocumentCategory.policeReport)),
      isNull,
    );
    expect(await saved(), isEmpty);
  });

  test('the category list reloads after an upload', () async {
    final provider = categoryDocumentsProvider(DocumentCategory.policeReport);
    container.listen(provider, (_, _) {});
    final before = await container.read(provider.future);

    await uploader().upload([photo('a.jpg')], clientName: 'Test User 9');

    final after = await container.read(provider.future);
    expect(after.documents.length, before.documents.length + 1);
    expect(after.documents.first.clientName, 'Test User 9');
  });
}
