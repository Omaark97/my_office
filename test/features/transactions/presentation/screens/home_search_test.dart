import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/data/transaction_repository.dart';
import 'package:my_office/features/transactions/domain/transaction.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';
import 'package:my_office/features/transactions/presentation/screens/home_screen.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';
import 'package:my_office/features/transactions/presentation/widgets/transaction_search_bar.dart';

import '../../../../test_helpers.dart';

Transaction _transaction(String id, String clientName, {DateTime? received}) {
  final date = received ?? DateTime(2026, 12, 1, 12).toUtc();
  return Transaction(
    id: id,
    type: TransactionType.other,
    clientName: clientName,
    status: TransactionStatus.pending,
    dateReceived: date,
    createdBy: 'test-staff-uid',
    createdAt: date,
    updatedAt: date,
  );
}

Future<ProviderContainer> _pumpHome(
  WidgetTester tester, {
  InMemoryTransactionRepository? repository,
}) async {
  useIPhoneScreen(tester);
  final container = ProviderContainer.test(
    overrides: [
      transactionRepositoryProvider.overrideWithValue(
        repository ?? InMemoryTransactionRepository(),
      ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: HomeScreen(title: 'Home')),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Finder _listed(String clientName) => find.widgetWithText(ListTile, clientName);

void _expectEachLineCentered(WidgetTester tester, List<Finder> items) {
  final screenWidth =
      tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final lines = <double, List<Rect>>{};
  for (final item in items) {
    final rect = tester.getRect(item);
    final line = lines.keys.firstWhere(
      (middle) => (middle - rect.center.dy).abs() < 8,
      orElse: () => rect.center.dy,
    );
    lines.putIfAbsent(line, () => []).add(rect);
  }
  for (final line in lines.values) {
    final left = line.map((rect) => rect.left).reduce(min);
    final right = screenWidth - line.map((rect) => rect.right).reduce(max);
    expect(left, greaterThanOrEqualTo(0));
    expect(right, greaterThanOrEqualTo(0));
    expect(left, closeTo(right, 1), reason: 'every line is centered');
  }
}

Future<void> _typeName(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TransactionSearchField), text);
  await tester.pump(searchTypingPause);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('typing a name searches after a short pause', (tester) async {
    await _pumpHome(tester);

    await tester.enterText(find.byType(TransactionSearchField), 'user 3');
    await tester.pump(const Duration(milliseconds: 100));
    expect(_listed('Test User 1'), findsOneWidget);

    await tester.pump(searchTypingPause);
    await tester.pumpAndSettle();
    expect(_listed('Test User 3'), findsOneWidget);
    expect(_listed('Test User 1'), findsNothing);
  });

  group('the keyboard closes', () {
    bool keyboardOpen(WidgetTester tester) => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;

    Future<void> openKeyboard(WidgetTester tester) async {
      await tester.tap(find.byType(TransactionSearchField));
      await tester.pumpAndSettle();
      expect(keyboardOpen(tester), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }

    testWidgets('when the list is scrolled', (tester) async {
      await _pumpHome(tester);
      await openKeyboard(tester);

      await tester.drag(_listed('Test User 2'), const Offset(0, -100));
      await tester.pumpAndSettle();

      expect(keyboardOpen(tester), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester
            .widget<ListView>(
              find.ancestor(
                of: _listed('Test User 2'),
                matching: find.byType(ListView),
              ),
            )
            .keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    });

    testWidgets('when tapping outside the search field', (tester) async {
      await _pumpHome(tester);
      await openKeyboard(tester);

      await tester.tap(find.text('Quick Access'));
      await tester.pumpAndSettle();

      expect(keyboardOpen(tester), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('with the search key, which also searches right away', (
      tester,
    ) async {
      await _pumpHome(tester);
      await openKeyboard(tester);
      await tester.enterText(find.byType(TransactionSearchField), 'user 3');

      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump();

      expect(keyboardOpen(tester), isFalse);
      expect(_listed('Test User 3'), findsOneWidget);
      expect(_listed('Test User 1'), findsNothing);
    });

    testWidgets('but stays open while typing in the field', (tester) async {
      await _pumpHome(tester);
      await openKeyboard(tester);

      await tester.tap(find.byType(TransactionSearchField));
      await tester.pumpAndSettle();

      expect(keyboardOpen(tester), isTrue);
    });
  });

  testWidgets('a family name finds the client, in Arabic and English', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      repository: InMemoryTransactionRepository(
        transactions: [
          _transaction('a', 'أحمد الخطيب'),
          _transaction('b', 'El-Khatib'),
          _transaction('c', 'Test User 1'),
        ],
        documents: const {},
      ),
    );

    await _typeName(tester, 'خطيب');
    expect(_listed('أحمد الخطيب'), findsOneWidget);
    expect(_listed('Test User 1'), findsNothing);

    await _typeName(tester, 'khatib');
    expect(_listed('El-Khatib'), findsOneWidget);
    expect(_listed('أحمد الخطيب'), findsNothing);
  });

  testWidgets('no match shows a clear message', (tester) async {
    await _pumpHome(tester);

    await _typeName(tester, 'nobody');

    expect(find.text('No matching transactions'), findsOneWidget);
  });

  testWidgets('the clear icon empties the name and shows everything', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _typeName(tester, 'user 3');

    await tester.tap(find.byTooltip('Clear name'));
    await tester.pumpAndSettle();

    expect(_listed('Test User 1'), findsOneWidget);
    expect(_listed('Test User 3'), findsOneWidget);
  });

  testWidgets('the type filter is picked from the sheet and can be removed', (
    tester,
  ) async {
    await _pumpHome(tester);

    await tester.tap(find.text('Type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(TransactionType.lienRelease.label).last);
    await tester.pumpAndSettle();

    expect(_listed('Test User 3'), findsOneWidget);
    expect(_listed('Test User 1'), findsNothing);
    expect(
      find.widgetWithText(InputChip, TransactionType.lienRelease.label),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Remove filter'));
    await tester.pumpAndSettle();
    expect(_listed('Test User 1'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Type'), findsOneWidget);
  });

  testWidgets('the status filter shows only that status', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('Status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed').last);
    await tester.pumpAndSettle();

    expect(_listed('Test User 1'), findsOneWidget);
    expect(_listed('Test User 3'), findsOneWidget);
    expect(_listed('Test User 2'), findsNothing);
  });

  group('the filter row is centered under the search bar', () {
    Finder chip(String label) => find.widgetWithText(InputChip, label);

    testWidgets('with no filters', (tester) async {
      await _pumpHome(tester);

      _expectEachLineCentered(tester, [
        chip('Type'),
        chip('Status'),
        chip('Dates'),
      ]);
    });

    testWidgets('with Clear all added', (tester) async {
      final container = await _pumpHome(tester);

      container
          .read(transactionSearchProvider.notifier)
          .setStatus(TransactionStatus.pending);
      await tester.pumpAndSettle();

      _expectEachLineCentered(tester, [
        chip('Type'),
        chip('Pending'),
        chip('Dates'),
        find.widgetWithText(TextButton, 'Clear all'),
      ]);
    });

    testWidgets('long labels wrap to more lines, each centered', (
      tester,
    ) async {
      final container = await _pumpHome(tester);

      container.read(transactionSearchProvider.notifier)
        ..setType(TransactionType.privateCarOwnershipTransfer)
        ..setDays(DateTime(2024, 5, 1), DateTime(2024, 5, 31));
      await tester.pumpAndSettle();

      final items = [
        chip(TransactionType.privateCarOwnershipTransfer.label),
        chip('Status'),
        chip('2024-05-01 to 2024-05-31'),
        find.widgetWithText(TextButton, 'Clear all'),
      ];
      expect(
        tester.getRect(items.last).top,
        greaterThan(tester.getRect(items.first).bottom),
        reason: 'the row wraps instead of running off the screen',
      );
      _expectEachLineCentered(tester, items);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the dates chip opens a date range picker', (tester) async {
    await _pumpHome(tester);
    tester.view.physicalSize = const Size(2400, 2532);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dates'));
    await tester.pumpAndSettle();

    expect(find.text('Select range'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('a date range shows on its chip and filters the list', (
    tester,
  ) async {
    final container = await _pumpHome(tester);

    container
        .read(transactionSearchProvider.notifier)
        .setDays(DateTime(2024, 5, 1), DateTime(2024, 5, 31));
    await tester.pumpAndSettle();

    expect(find.text('2024-05-01 to 2024-05-31'), findsOneWidget);
    expect(_listed('Test User 1'), findsOneWidget);
    expect(_listed('Test User 4'), findsOneWidget);
    expect(_listed('Test User 2'), findsNothing);
    expect(_listed('Test User 3'), findsNothing);
  });

  testWidgets('Clear all removes the name and every filter', (tester) async {
    await _pumpHome(tester);
    await _typeName(tester, 'user 3');
    await tester.tap(find.text('Status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Clear all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();

    expect(find.text('Clear all'), findsNothing);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byType(TransactionSearchField),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(_listed('Test User 2'), findsOneWidget);
  });

  testWidgets('Load more adds the next page at the end of the list', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      repository: InMemoryTransactionRepository(
        transactions: [
          for (var i = 0; i < transactionPageSize + 2; i++)
            _transaction(
              'tx-${i.toString().padLeft(3, '0')}',
              'Test User $i',
              received: DateTime(2026, 1, 1, 12).add(Duration(days: i)).toUtc(),
            ),
        ],
        documents: const {},
      ),
    );

    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Load more'),
      300,
      scrollable: list,
    );
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      _listed('Test User 0'),
      300,
      scrollable: list,
    );
    expect(_listed('Test User 0'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
  });
}
