import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/data/firestore_standalone_document_repository.dart';
import 'package:my_office/features/documents/data/in_memory_standalone_document_repository.dart';
import 'package:my_office/features/documents/data/standalone_document_repository.dart';
import 'package:my_office/features/documents/domain/document_storage.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';

void main() {
  final implementations = <String, StandaloneDocumentRepository Function()>{
    'InMemoryStandaloneDocumentRepository': () {
      var tick = 0;
      return InMemoryStandaloneDocumentRepository(
        clock: () => DateTime.utc(2026, 12, 1).add(Duration(minutes: tick++)),
      );
    },
    'FirestoreStandaloneDocumentRepository': () =>
        FirestoreStandaloneDocumentRepository(
          firestore: FakeFirebaseFirestore(),
        ),
  };

  for (final entry in implementations.entries) {
    group(entry.key, () {
      late StandaloneDocumentRepository repository;

      setUp(() => repository = entry.value());

      Future<String> add(
        String clientName, {
        DocumentCategory category = DocumentCategory.policeReport,
        String? note,
      }) async {
        final id = repository.newId();
        await repository.create(
          id,
          NewStandaloneDocument(
            name: 'Page',
            mimeType: 'image/jpeg',
            sizeBytes: 1200,
            storagePath: standaloneDocumentPath(
              documentId: id,
              extension: 'jpg',
            ),
            details: StandaloneDetails(
              clientName: clientName,
              note: note,
              category: category,
            ),
          ),
          uploadedBy: 'staff-uid',
        );
        return id;
      }

      test('creates a document and reads it back', () async {
        final id = await add('Test User 1', note: 'Copy');

        final saved = await repository.get(id);
        expect(saved!.clientName, 'Test User 1');
        expect(saved.note, 'Copy');
        expect(saved.storagePath, 'standaloneDocuments/$id.jpg');
        expect(saved.uploadedBy, 'staff-uid');
        expect(saved.isAttached, isFalse);
        expect(await repository.get('missing'), isNull);
      });

      test('lists one category, newest first', () async {
        await add('Test User 1');
        await add('Test User 2', category: DocumentCategory.saleDeed);
        await add('Test User 3');

        final page = await repository.byCategory(
          DocumentCategory.policeReport,
          limit: 50,
        );

        expect(page.documents.map((d) => d.clientName), [
          'Test User 3',
          'Test User 1',
        ]);
        expect(page.next, isNull);
      });

      test('pages continue without gaps or repeats', () async {
        for (var i = 0; i < 5; i++) {
          await add('Test User $i');
        }

        final first = await repository.byCategory(
          DocumentCategory.policeReport,
          limit: 3,
        );
        final second = await repository.byCategory(
          DocumentCategory.policeReport,
          limit: 3,
          after: first.next,
        );

        expect(first.documents, hasLength(3));
        expect(second.documents, hasLength(2));
        expect(second.next, isNull);
        expect(
          {...first.documents, ...second.documents}.map((d) => d.id).toSet(),
          hasLength(5),
        );
      });

      test('corrects name, note and category only', () async {
        final id = await add('Test Usr 1', note: 'Copy');

        await repository.correct(
          id,
          const StandaloneDetails(
            clientName: 'Test User 1',
            category: DocumentCategory.saleDeed,
          ),
          correctedBy: 'staff-uid',
        );

        final corrected = (await repository.get(id))!;
        expect(corrected.clientName, 'Test User 1');
        expect(corrected.note, isNull);
        expect(corrected.category, DocumentCategory.saleDeed);
        expect(corrected.correctedBy, 'staff-uid');
        expect(corrected.correctedAt, isNotNull);
        expect(corrected.storagePath, 'standaloneDocuments/$id.jpg');
        expect(corrected.isAttached, isFalse);
      });

      test('attaching links the document to a transaction', () async {
        final id = await add('Test User 1');
        await add('Test User 2');

        await repository.attach(id, transactionId: 'tx-1', attachedBy: 'u');

        final attached = (await repository.get(id))!;
        expect(attached.transactionId, 'tx-1');
        expect(attached.attachedBy, 'u');
        expect(attached.attachedAt, isNotNull);
        expect((await repository.attachedTo('tx-1')).map((d) => d.id), [id]);
        expect(await repository.attachedTo('tx-2'), isEmpty);
      });
    });
  }

  test('the in-memory version refuses a second attach', () async {
    final repository = InMemoryStandaloneDocumentRepository();
    final id = repository.newId();
    await repository.create(
      id,
      const NewStandaloneDocument(
        name: 'Page',
        mimeType: 'application/pdf',
        sizeBytes: 10,
        storagePath: 'standaloneDocuments/x.pdf',
        details: StandaloneDetails(
          clientName: 'Test User 1',
          category: DocumentCategory.other,
        ),
      ),
      uploadedBy: 'u',
    );
    await repository.attach(id, transactionId: 'tx-1', attachedBy: 'u');

    await expectLater(
      repository.attach(id, transactionId: 'tx-2', attachedBy: 'u'),
      throwsStateError,
    );
  });
}
