import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/app/app.dart';
import 'package:my_office/app/router.dart';
import 'package:my_office/app/routes.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/documents/data/in_memory_standalone_document_repository.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../features/auth/fake_auth_repository.dart';
import '../test_helpers.dart';

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
  useIPhoneScreen(tester);
  final container = ProviderContainer.test(
    overrides: [
      transactionRepositoryProvider.overrideWithValue(
        InMemoryTransactionRepository(),
      ),
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(signedInUser: testUser),
      ),
      standaloneDocumentRepositoryProvider.overrideWithValue(
        InMemoryStandaloneDocumentRepository(),
      ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const MyApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  test('category paths use the fixed category key', () {
    expect(
      AppRoutes.categoryDocuments(DocumentCategory.powerOfAttorney),
      '/documents/category/powerOfAttorney',
    );
  });

  testWidgets('tapping a transaction opens its details, back returns home', (
    tester,
  ) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Test User 2'));
    await tester.pumpAndSettle();

    expect(find.text('Transaction Details'), findsOneWidget);
    expect(find.text("Driver's License Renewal"), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Quick Access'), findsOneWidget);
  });

  testWidgets('tapping a Quick Access card opens the gallery', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Identification Documents'));
    await tester.pumpAndSettle();

    expect(find.text('Identification Documents'), findsOneWidget);
    expect(find.text('Quick Access'), findsNothing);
  });

  testWidgets('opens a category whose label contains "/"', (tester) async {
    final container = await _pumpApp(tester);

    container
        .read(routerProvider)
        .push(AppRoutes.categoryDocuments(DocumentCategory.powerOfAttorney));
    await tester.pumpAndSettle();

    expect(find.text('Special/General Power of Attorney'), findsOneWidget);
    expect(find.text('Quick Access'), findsNothing);
  });

  testWidgets('an unknown category key shows a message', (tester) async {
    final container = await _pumpApp(tester);

    container.read(routerProvider).push('/documents/category/spaceship');
    await tester.pumpAndSettle();

    expect(find.text('Category not found'), findsOneWidget);
  });

  testWidgets('every Quick Access card opens its own category', (tester) async {
    final container = await _pumpApp(tester);

    for (final category in DocumentCategory.values) {
      final card = find.text(category.label).first;
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(AppBar, category.label),
        findsOneWidget,
        reason: category.label,
      );
      expect(find.text('Scan / Add'), findsOneWidget);
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a transaction path opens that transaction', (tester) async {
    final container = await _pumpApp(tester);

    container.read(routerProvider).push(AppRoutes.transaction('test-4'));
    await tester.pumpAndSettle();

    expect(find.text('Private Car Ownership Transfer'), findsOneWidget);
    expect(find.text('Test User 4'), findsOneWidget);
  });
}
