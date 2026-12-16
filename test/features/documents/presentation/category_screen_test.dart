import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/app/app.dart';
import 'package:my_office/app/router.dart';
import 'package:my_office/app/routes.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/documents/data/category_feed.dart';
import 'package:my_office/features/documents/data/temporary_document_files.dart';
import 'package:my_office/features/documents/domain/document_files.dart';
import 'package:my_office/features/documents/domain/document_storage.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/documents/presentation/document_providers.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../../../test_helpers.dart';
import '../../auth/fake_auth_repository.dart';
import '../category_test_data.dart';
import '../document_fakes.dart';

final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _Harness {
  _Harness({CategoryTestData? data}) : data = data ?? CategoryTestData();

  final CategoryTestData data;
  final storage = FakeDocumentStorage();
  final picker = FakeDocumentPicker();
  final opener = FakeDocumentOpener();
  final sharer = FakeDocumentSharer();
  late Directory tempDir;
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, DocumentCategory category) async {
    useIPhoneScreen(tester);
    tempDir = Directory.systemTemp.createTempSync('my_office_category_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInUser: testUser),
        ),
        transactionRepositoryProvider.overrideWithValue(data.transactions),
        standaloneDocumentRepositoryProvider.overrideWithValue(data.standalone),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 15, 10, 30)),
        documentStorageProvider.overrideWithValue(storage),
        imageCompressorProvider.overrideWithValue(FakeImageCompressor()),
        documentPickerProvider.overrideWithValue(picker),
        documentOpenerProvider.overrideWithValue(opener),
        documentSharerProvider.overrideWithValue(sharer),
        temporaryDocumentFilesProvider.overrideWithValue(
          TemporaryDocumentFiles(baseDirectory: () async => tempDir),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).push(AppRoutes.categoryDocuments(category));
    await tester.pumpAndSettle();
  }

  Future<String> storedStandalone(
    String clientName, {
    required String mimeType,
    required Uint8List bytes,
    String? note,
  }) async {
    final id = data.standalone.newId();
    final path = standaloneDocumentPath(
      documentId: id,
      extension: mimeType == pdfMimeType ? 'pdf' : 'png',
    );
    storage.files[path] = bytes;
    await data.standalone.create(
      id,
      NewStandaloneDocument(
        name: 'Stored $id',
        mimeType: mimeType,
        sizeBytes: bytes.length,
        storagePath: path,
        details: StandaloneDetails(
          clientName: clientName,
          note: note,
          category: DocumentCategory.policeReport,
        ),
      ),
      uploadedBy: 'staff-uid',
    );
    return id;
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapAndWait(
  WidgetTester tester,
  Finder finder,
  bool Function() done,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(finder);
    for (var i = 0; i < 50 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pumpAndSettle();
}

PickedDocumentFile _photo(String name) =>
    PickedDocumentFile(path: '/photos/$name', name: name);

void main() {
  testWidgets('lists transaction and standalone documents, newest first', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.data.addStandalone('Test User S1', 20);
    await harness.open(tester, DocumentCategory.policeReport);

    expect(find.text('Police Reports'), findsOneWidget);
    final names = [
      for (final text in tester.widgetList<Text>(find.textContaining(' • ')))
        text.data!,
    ];
    expect(names, [
      'Test User B • 2026-12-01',
      'Test User S1 • 2026-12-01',
      'Test User A • 2026-12-01',
    ]);
    expect(find.text('Transaction'), findsNWidgets(2));
    expect(find.text('Standalone'), findsOneWidget);
  });

  testWidgets('an empty category says so', (tester) async {
    final harness = _Harness();
    await harness.open(tester, DocumentCategory.inheritanceCertificate);

    expect(find.text('No Inheritance Certificates yet'), findsOneWidget);
    expect(find.text('Scan / Add'), findsOneWidget);
  });

  group('Scan / Add', () {
    testWidgets('photos are saved with the client name and note', (
      tester,
    ) async {
      final harness = _Harness();
      harness.picker.photos = [_photo('a.jpg'), _photo('b.jpg')];
      await harness.open(tester, DocumentCategory.policeReport);

      await _tap(tester, find.text('Scan / Add'));
      expect(find.text('Scan document'), findsOneWidget);
      expect(find.text('Choose PDF'), findsOneWidget);
      await _tap(tester, find.text('Choose photos'));

      expect(find.text('WHO ARE THESE 2 PAGES FOR?'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Client name'),
        'أحمد الخطيب',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Note (optional)'),
        'Copy for the file',
      );
      await _tap(tester, find.text('Add to Police Reports'));

      expect(find.text('2 documents added'), findsOneWidget);
      expect(find.text('أحمد الخطيب • 2026-12-01'), findsNWidgets(2));
      final saved = (await harness.data.standalone.byCategory(
        DocumentCategory.policeReport,
        limit: 50,
      )).documents;
      expect(saved, hasLength(2));
      expect(saved.map((d) => d.note).toSet(), {'Copy for the file'});
      expect(
        harness.storage.uploads.map((u) => u.path),
        everyElement(startsWith('standaloneDocuments/')),
      );
    });

    testWidgets('the client name is required', (tester) async {
      final harness = _Harness();
      harness.picker.camera = [_photo('a.jpg')];
      await harness.open(tester, DocumentCategory.policeReport);

      await _tap(tester, find.text('Scan / Add'));
      await _tap(tester, find.text('Take photo'));
      expect(find.text('WHO IS THIS DOCUMENT FOR?'), findsOneWidget);
      await _tap(tester, find.text('Add to Police Reports'));

      expect(find.text("Enter the client's name"), findsOneWidget);
      expect(harness.storage.uploads, isEmpty);
    });

    testWidgets('closing the form uploads nothing, and scans are cleared', (
      tester,
    ) async {
      final harness = _Harness();
      harness.picker.scanned = [_photo('page_1.jpg')];
      await harness.open(tester, DocumentCategory.policeReport);

      await _tap(tester, find.text('Scan / Add'));
      await _tap(tester, find.text('Scan document'));
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();

      expect(harness.storage.uploads, isEmpty);
      expect(harness.picker.clearScannedPagesCalls, 1);
    });
  });

  group('a standalone document', () {
    testWidgets('opens its page with client, note and category', (
      tester,
    ) async {
      final harness = _Harness();
      await harness.storedStandalone(
        'Test User S1',
        mimeType: 'image/png',
        bytes: _onePixelPng,
        note: 'Front page',
      );
      await harness.open(tester, DocumentCategory.policeReport);

      await _tap(tester, find.text('Test User S1 • 2026-12-01'));

      expect(find.text('Standalone Document'), findsOneWidget);
      expect(find.text('Test User S1'), findsOneWidget);
      expect(find.text('Front page'), findsOneWidget);
      expect(find.text('Police Reports'), findsOneWidget);
    });

    testWidgets('an image opens full screen with Share / Print', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await harness.storedStandalone(
        'Test User S1',
        mimeType: 'image/png',
        bytes: _onePixelPng,
      );
      await harness.open(tester, DocumentCategory.policeReport);
      harness.container
          .read(routerProvider)
          .push(AppRoutes.standaloneDocument(id));
      await tester.pumpAndSettle();

      await _tap(tester, find.text('Stored $id'));

      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byTooltip('Share / Print'), findsOneWidget);
    });

    testWidgets('a PDF opens in the iOS viewer and can be shared', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await harness.storedStandalone(
        'Test User S1',
        mimeType: pdfMimeType,
        bytes: fakePdfBytes,
      );
      await harness.open(tester, DocumentCategory.policeReport);
      harness.container
          .read(routerProvider)
          .push(AppRoutes.standaloneDocument(id));
      await tester.pumpAndSettle();

      await _tapAndWait(
        tester,
        find.text('Stored $id'),
        () => harness.opener.openedPaths.isNotEmpty,
      );
      expect(harness.opener.openedPaths, hasLength(1));

      await _tapAndWait(
        tester,
        find.byTooltip('Share / Print Stored $id'),
        () => harness.sharer.shared.isNotEmpty,
      );
      expect(harness.sharer.shared.single.mimeType, pdfMimeType);
    });
  });

  testWidgets('a transaction document can be shared from the list', (
    tester,
  ) async {
    final harness = _Harness();
    final b1 = testTransactionDocument('tx-b', 'b1', 50);
    harness.storage.files[b1.storagePath] = _onePixelPng;
    await harness.open(tester, DocumentCategory.policeReport);

    await _tapAndWait(
      tester,
      find.byTooltip('Share / Print Document b1'),
      () => harness.sharer.shared.isNotEmpty,
    );

    expect(harness.sharer.shared, hasLength(1));
  });

  testWidgets('Load more adds the next page', (tester) async {
    final harness = _Harness(data: CategoryTestData(documents: const {}));
    for (var i = 0; i < categoryPageSize + 2; i++) {
      await harness.data.addStandalone('Test User $i', i);
    }
    await harness.open(tester, DocumentCategory.policeReport);

    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Load more'),
      300,
      scrollable: list,
    );
    await _tap(tester, find.text('Load more'));
    await tester.scrollUntilVisible(
      find.text('Test User 0 • 2026-12-01'),
      300,
      scrollable: list,
    );

    expect(find.text('Load more'), findsNothing);
  });

  group('editing and attaching', () {
    Future<String> openStandalonePage(
      WidgetTester tester,
      _Harness harness, {
      String clientName = 'Test User A',
    }) async {
      final id = await harness.storedStandalone(
        clientName,
        mimeType: pdfMimeType,
        bytes: fakePdfBytes,
      );
      await harness.open(tester, DocumentCategory.policeReport);
      harness.container
          .read(routerProvider)
          .push(AppRoutes.standaloneDocument(id));
      await tester.pumpAndSettle();
      return id;
    }

    testWidgets('the client name, note and category can be corrected', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await openStandalonePage(tester, harness, clientName: 'Tst');

      await _tap(tester, find.byTooltip('Edit details'));
      expect(find.text('EDIT DETAILS'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Client name'),
        'Test User A',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Note (optional)'),
        'Second copy',
      );
      await _tap(tester, find.text('Police Reports').last);
      await _tap(tester, find.text('Vehicle Sale Deeds').last);
      await _tap(tester, find.text('Save changes'));

      expect(find.text('Details saved'), findsOneWidget);
      expect(find.text('Test User A'), findsOneWidget);
      expect(find.text('Second copy'), findsOneWidget);
      expect(find.text('Vehicle Sale Deeds'), findsOneWidget);
      final saved = (await harness.data.standalone.get(id))!;
      expect(saved.category, DocumentCategory.saleDeed);
      expect(saved.correctedBy, testUser.uid);
      expect(saved.storagePath, 'standaloneDocuments/$id.pdf');
    });

    testWidgets('attaching searches for the client and asks first', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await openStandalonePage(tester, harness);

      expect(find.text('Not attached to a transaction'), findsOneWidget);
      await _tap(tester, find.text('Attach to transaction'));

      expect(find.text('Attach to Transaction'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Test User A'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Test User B'), findsNothing);
      await _tap(tester, find.widgetWithText(ListTile, 'Test User A'));

      expect(find.text('Attach to this transaction?'), findsOneWidget);
      expect(
        find.textContaining('Document client: Test User A'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Transaction client: Test User A'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(ElevatedButton, 'Attach'));

      expect(find.text('Document attached'), findsOneWidget);
      expect(find.text('Not attached to a transaction'), findsNothing);
      expect(find.text('Attach to transaction'), findsNothing);
      expect(find.textContaining('Attached 2026-12-01'), findsOneWidget);
      expect((await harness.data.standalone.get(id))!.transactionId, 'tx-a');
    });

    testWidgets('a different client name is shown and still allowed', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await openStandalonePage(
        tester,
        harness,
        clientName: 'Test Agent 9',
      );

      await _tap(tester, find.text('Attach to transaction'));
      await _tap(tester, find.byTooltip('Clear name'));
      await _tap(tester, find.widgetWithText(ListTile, 'Test User B'));

      expect(
        find.textContaining('Document client: Test Agent 9'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Transaction client: Test User B'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(ElevatedButton, 'Attach'));

      expect((await harness.data.standalone.get(id))!.transactionId, 'tx-b');
    });

    testWidgets('cancelled transactions cannot be picked', (tester) async {
      final harness = _Harness();
      await openStandalonePage(tester, harness);

      await _tap(tester, find.text('Attach to transaction'));
      await _tap(tester, find.byTooltip('Clear name'));
      final cancelled = find.widgetWithText(ListTile, 'Test User C');

      expect(tester.widget<ListTile>(cancelled).enabled, isFalse);
      expect(find.textContaining('cannot receive documents'), findsOneWidget);
      await _tap(tester, cancelled);
      expect(find.text('Attach to Transaction'), findsOneWidget);
    });

    testWidgets('saying no in the confirmation attaches nothing', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await openStandalonePage(tester, harness);

      await _tap(tester, find.text('Attach to transaction'));
      await _tap(tester, find.widgetWithText(ListTile, 'Test User A'));
      await _tap(tester, find.text('Keep it'));

      expect(find.text('Not attached to a transaction'), findsOneWidget);
      expect((await harness.data.standalone.get(id))!.isAttached, isFalse);
    });

    testWidgets('the picker does not change the home search', (tester) async {
      final harness = _Harness();
      await openStandalonePage(tester, harness);

      await _tap(tester, find.text('Attach to transaction'));

      expect(
        harness.container.read(transactionSearchProvider).hasFilters,
        isFalse,
      );
    });

    testWidgets('an attached document shows on its transaction page', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await harness.storedStandalone(
        'Test User A',
        mimeType: pdfMimeType,
        bytes: fakePdfBytes,
      );
      await harness.data.standalone.attach(
        id,
        transactionId: 'tx-a',
        attachedBy: 'staff-uid',
      );
      await harness.open(tester, DocumentCategory.policeReport);
      expect(find.text('Standalone • Attached'), findsOneWidget);

      harness.container
          .read(routerProvider)
          .push(AppRoutes.transaction('tx-a'));
      await tester.pumpAndSettle();

      expect(find.text('3 files'), findsOneWidget);
      expect(find.text('Added separately'), findsOneWidget);
      await _tap(tester, find.text('Added separately'));
      expect(find.text('Standalone Document'), findsOneWidget);
      expect(find.text('Attach to transaction'), findsNothing);
    });
  });
}
