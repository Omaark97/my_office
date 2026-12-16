import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/documents/presentation/standalone_actions.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../category_test_data.dart';

void main() {
  late CategoryTestData data;
  late ProviderContainer container;

  ProviderContainer containerFor({String? uid = 'staff-uid'}) {
    return ProviderContainer.test(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(data.transactions),
        standaloneDocumentRepositoryProvider.overrideWithValue(data.standalone),
        currentUserIdProvider.overrideWithValue(uid),
      ],
    );
  }

  setUp(() {
    data = CategoryTestData();
    container = containerFor();
  });

  StandaloneActions actions() => container.read(standaloneActionsProvider);

  group('correct', () {
    test('saves the cleaned name, note and category with who did it', () async {
      final id = await data.addStandalone('Test Usr 1', 5);

      await actions().correct(
        id,
        const StandaloneDetails(
          clientName: ' Test User 1 ',
          note: ' Second copy ',
          category: DocumentCategory.saleDeed,
        ),
      );

      final corrected = (await data.standalone.get(id))!;
      expect(corrected.clientName, 'Test User 1');
      expect(corrected.note, 'Second copy');
      expect(corrected.category, DocumentCategory.saleDeed);
      expect(corrected.correctedBy, 'staff-uid');
    });

    test('moves the document to its new category list', () async {
      final id = await data.addStandalone('Test User 1', 5);
      final police = categoryDocumentsProvider(DocumentCategory.policeReport);
      final deeds = categoryDocumentsProvider(DocumentCategory.saleDeed);
      container.listen(police, (_, _) {});
      container.listen(deeds, (_, _) {});
      await container.read(police.future);
      await container.read(deeds.future);

      await actions().correct(
        id,
        const StandaloneDetails(
          clientName: 'Test User 1',
          category: DocumentCategory.saleDeed,
        ),
      );

      final policeAfter = await container.read(police.future);
      final deedsAfter = await container.read(deeds.future);
      expect(policeAfter.documents.where((d) => d.isStandalone), isEmpty);
      expect(
        deedsAfter.documents.where((d) => d.isStandalone).single.file.id,
        id,
      );
    });

    test('refuses an empty name and when nobody is signed in', () async {
      final id = await data.addStandalone('Test User 1', 5);

      await expectLater(
        actions().correct(
          id,
          const StandaloneDetails(
            clientName: ' ',
            category: DocumentCategory.other,
          ),
        ),
        throwsArgumentError,
      );
      container = containerFor(uid: null);
      await expectLater(
        actions().correct(
          id,
          const StandaloneDetails(
            clientName: 'Test User 1',
            category: DocumentCategory.other,
          ),
        ),
        throwsStateError,
      );
    });
  });

  group('attach', () {
    test('attaches to a pending transaction and shows it there', () async {
      final id = await data.addStandalone('Test User 1', 5);
      final attached = attachedStandaloneDocumentsProvider('tx-a');
      container.listen(attached, (_, _) {});
      expect(await container.read(attached.future), isEmpty);

      await actions().attach(id, 'tx-a');

      expect((await data.standalone.get(id))!.transactionId, 'tx-a');
      expect((await container.read(attached.future)).single.id, id);
    });

    test('attaches to a completed transaction', () async {
      final id = await data.addStandalone('Test User 1', 5);

      await actions().attach(id, 'tx-b');

      expect((await data.standalone.get(id))!.attachedBy, 'staff-uid');
    });

    test('refuses cancelled or missing transactions', () async {
      final id = await data.addStandalone('Test User 1', 5);

      await expectLater(
        actions().attach(id, 'tx-c'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Cancelled'),
          ),
        ),
      );
      await expectLater(actions().attach(id, 'missing'), throwsStateError);
      expect((await data.standalone.get(id))!.isAttached, isFalse);
    });

    test('can only attach once', () async {
      final id = await data.addStandalone('Test User 1', 5);
      await actions().attach(id, 'tx-a');

      await expectLater(
        actions().attach(id, 'tx-b'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('already attached'),
          ),
        ),
      );
      expect((await data.standalone.get(id))!.transactionId, 'tx-a');
    });
  });
}
