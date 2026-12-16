import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/presentation/category_providers.dart';
import 'package:my_office/features/documents/data/in_memory_standalone_document_repository.dart';
import 'package:my_office/app/app.dart';
import 'package:my_office/app/router.dart';
import 'package:my_office/app/routes.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/price_records/data/in_memory_price_record_repository.dart';
import 'package:my_office/features/price_records/domain/price_record_choices.dart';
import 'package:my_office/features/price_records/domain/price_record_draft.dart';
import 'package:my_office/features/price_records/presentation/price_record_providers.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

import '../../auth/fake_auth_repository.dart';
import '../../../test_helpers.dart';

final _now = DateTime(2026, 12, 14, 10);

class _Harness {
  final transactions = InMemoryTransactionRepository();
  final records = InMemoryPriceRecordRepository();
  late ProviderContainer container;

  Future<void> start(WidgetTester tester) async {
    useIPhoneScreen(tester);
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInUser: testUser),
        ),
        standaloneDocumentRepositoryProvider.overrideWithValue(
          InMemoryStandaloneDocumentRepository(),
        ),
        transactionRepositoryProvider.overrideWithValue(transactions),
        priceRecordRepositoryProvider.overrideWithValue(records),
        clockProvider.overrideWithValue(() => _now),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> go(WidgetTester tester, String location) async {
    container.read(routerProvider).push(location);
    await tester.pumpAndSettle();
  }
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Finder _inSheet(String label) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(_field(label));
  await tester.enterText(_field(label), text);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String rowText, String option) async {
  await _tap(tester, find.text(rowText).first);
  await _tap(tester, _inSheet(option));
}

Future<void> _fillNewImport(
  WidgetTester tester, {
  String make = 'TOYOTA',
  String model = 'COROLLA',
  String year = '2019',
  String entryYear = '2020',
  String price = '12500',
}) async {
  await _choose(tester, 'Choose a make', make);
  await _type(tester, 'Model (as on the papers)', model);
  await _type(tester, 'Manufacturing year', year);
  await _choose(tester, 'Choose', '4');
  await _choose(tester, 'Choose', 'SEDAN');
  await _type(tester, 'Entry year', entryYear);
  await _type(tester, 'Price at registration (USD)', price);
}

Future<void> _save(WidgetTester tester) =>
    _tap(tester, find.widgetWithText(ElevatedButton, 'Save Price Record'));

void main() {
  testWidgets('the home screen opens the price records list', (tester) async {
    final harness = _Harness();
    await harness.start(tester);

    await _tap(tester, find.byTooltip('Price records'));

    expect(find.text('Price Records'), findsOneWidget);
    expect(find.text('No price records yet'), findsOneWidget);
  });

  testWidgets('an external car can be added from the list', (tester) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.priceRecords);

    await _tap(tester, find.byTooltip('Add price record'));
    await _fillNewImport(tester);
    await _save(tester);

    expect(find.text('Price Records'), findsOneWidget);
    expect(find.text('TOYOTA COROLLA 2019'), findsOneWidget);
    expect(find.text('\$12,500 · 2026-12-14 · External'), findsOneWidget);
    final saved = (await harness.records.getRecords()).single;
    expect(saved.source, PriceRecordSource.external);
    expect(saved.cylinders, CylinderCount.four);
    expect(saved.entryYear, 2020);
    expect(saved.lastRegistrationDate, isNull);
  });

  testWidgets('saving an empty form shows what is missing', (tester) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    await _save(tester);

    for (final message in [
      'Choose the make',
      'Enter the model',
      'Enter the manufacturing year',
      'Choose the number of cylinders',
      'Choose the body type',
      'Enter the entry year',
      'Enter the price in USD',
    ]) {
      expect(find.text(message), findsOneWidget, reason: message);
    }
    expect(await harness.records.getRecords(), isEmpty);
  });

  testWidgets('models and make names with spaces are saved as typed', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    await _fillNewImport(tester, make: 'OTHER', model: '318 I');
    await _type(tester, 'Make name (as on the papers)', 'GREAT WALL MOTOR');
    await _save(tester);

    final saved = (await harness.records.getRecords()).single;
    expect(saved.model, '318 I');
    expect(saved.makeOther, 'GREAT WALL MOTOR');
  });

  testWidgets('the suggestion list matches models typed without spaces', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.records.createRecord(
      PriceRecordDraft(
        make: CarMake.bmw,
        model: '318 I',
        year: 2019,
        cylinders: CylinderCount.four,
        bodyType: BodyType.sedan,
        fullOption: false,
        registrationStatus: RegistrationStatus.newImport,
        entryYear: 2020,
        priceUsd: 15000,
        dateRegistered: DateTime.utc(2026, 12, 1, 10),
      ),
      createdBy: 'staff-uid',
    );
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    await _choose(tester, 'Choose a make', 'BMW');
    await _type(tester, 'Model (as on the papers)', '318');

    expect(find.widgetWithText(ListTile, '318 I'), findsOneWidget);
  });

  testWidgets('OTHER make requires the make name and keeps it', (tester) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    await _fillNewImport(tester, make: 'OTHER', model: 'SAGA');
    expect(_field('Make name (as on the papers)'), findsOneWidget);
    await _save(tester);
    expect(find.text('Enter the make name'), findsOneWidget);

    await _type(tester, 'Make name (as on the papers)', 'PROTON');
    await _save(tester);

    final saved = (await harness.records.getRecords()).single;
    expect(saved.make, CarMake.other);
    expect(saved.makeOther, 'PROTON');
  });

  testWidgets('choosing Already registered swaps the date field', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    expect(_field('Entry year'), findsOneWidget);
    await _tap(tester, find.text('Already registered'));

    expect(_field('Entry year'), findsNothing);
    expect(find.text('Last registration date'), findsOneWidget);

    await _save(tester);
    expect(find.text('Choose the last registration date'), findsOneWidget);
  });

  testWidgets(
    'an entry year before the manufacturing year minus one is refused',
    (tester) async {
      final harness = _Harness();
      await harness.start(tester);
      await harness.go(tester, AppRoutes.newPriceRecord);

      await _fillNewImport(tester, year: '2019', entryYear: '2017');
      await _save(tester);

      expect(find.text('Use a year from 2018 to 2026'), findsOneWidget);
      expect(await harness.records.getRecords(), isEmpty);
    },
  );

  testWidgets('an unusual price asks "Are you sure?" first', (tester) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);
    await _fillNewImport(tester, price: '300');

    await _save(tester);
    expect(find.text('Check the price'), findsOneWidget);
    await _tap(tester, find.text('Keep it'));
    expect(await harness.records.getRecords(), isEmpty);

    await _save(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save anyway'));
    expect((await harness.records.getRecords()).single.priceUsd, 300);
  });

  testWidgets('the model field suggests models already entered for the make', (
    tester,
  ) async {
    final harness = _Harness();
    for (final model in ['COROLLA', 'CAMRY']) {
      await harness.records.createRecord(
        PriceRecordDraft(
          make: CarMake.toyota,
          model: model,
          year: 2019,
          cylinders: CylinderCount.four,
          bodyType: BodyType.sedan,
          fullOption: false,
          registrationStatus: RegistrationStatus.newImport,
          entryYear: 2020,
          priceUsd: 12000,
          dateRegistered: DateTime.utc(2026, 12, 1, 10),
        ),
        createdBy: 'staff-uid',
      );
    }
    await harness.start(tester);
    await harness.go(tester, AppRoutes.newPriceRecord);

    await _choose(tester, 'Choose a make', 'TOYOTA');
    await _type(tester, 'Model (as on the papers)', 'CO');

    expect(find.widgetWithText(ListTile, 'COROLLA'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'CAMRY'), findsNothing);
    await _tap(tester, find.widgetWithText(ListTile, 'COROLLA'));
    expect(
      tester
          .widget<TextFormField>(_field('Model (as on the papers)'))
          .controller!
          .text,
      'COROLLA',
    );
  });

  testWidgets('a record can be corrected and deleted from the list', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.start(tester);
    await harness.go(tester, AppRoutes.priceRecords);
    await _tap(tester, find.byTooltip('Add price record'));
    await _fillNewImport(tester);
    await _save(tester);

    await _tap(tester, find.text('TOYOTA COROLLA 2019'));
    expect(find.text('Edit Price Record'), findsOneWidget);
    await _type(tester, 'Price at registration (USD)', '13000');
    await _save(tester);
    expect(find.text('\$13,000 · 2026-12-14 · External'), findsOneWidget);

    await _tap(tester, find.text('TOYOTA COROLLA 2019'));
    await _tap(tester, find.byTooltip('Delete'));
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Delete'));
    expect(find.text('No price records yet'), findsOneWidget);
    expect(await harness.records.getRecords(), isEmpty);
  });

  group('completing a transaction', () {
    Future<String> pendingCarRegistration(_Harness harness) {
      return harness.transactions.createTransaction(
        TransactionDraft(
          type: TransactionType.privateCarRegistration,
          clientName: 'Test User 6',
          dateReceived: DateTime.utc(2026, 12, 1, 12),
        ),
        createdBy: testUser.uid,
      );
    }

    Future<void> complete(WidgetTester tester) async {
      await _tap(
        tester,
        find.widgetWithText(ElevatedButton, 'Complete Transaction'),
      );
      await _tap(tester, find.widgetWithText(ElevatedButton, 'Complete'));
    }

    testWidgets(
      'a private car registration opens the price form, which can be skipped',
      (tester) async {
        final harness = _Harness();
        final id = await pendingCarRegistration(harness);
        await harness.start(tester);
        await harness.go(tester, AppRoutes.transaction(id));

        await complete(tester);
        expect(find.text('Price Record'), findsOneWidget);
        await _tap(tester, find.text('Skip for now'));

        expect(find.text('Transaction Details'), findsOneWidget);
        expect(find.text('PRICE RECORD'), findsOneWidget);
        expect(find.text('Add price record'), findsOneWidget);
        expect(await harness.records.getRecord(id), isNull);
      },
    );

    testWidgets('the record can be added later from the transaction page', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await pendingCarRegistration(harness);
      await harness.start(tester);
      await harness.go(tester, AppRoutes.transaction(id));
      await complete(tester);
      await _tap(tester, find.text('Skip for now'));

      await _tap(tester, find.text('Add price record'));
      await _fillNewImport(tester);
      await _save(tester);

      expect(find.text('Transaction Details'), findsOneWidget);
      expect(find.text('TOYOTA COROLLA 2019'), findsOneWidget);
      final saved = await harness.records.getRecord(id);
      expect(saved!.source, PriceRecordSource.office);
      expect(saved.transactionId, id);
    });

    testWidgets('other transaction types do not ask for a price', (
      tester,
    ) async {
      final harness = _Harness();
      await harness.start(tester);
      await harness.go(tester, AppRoutes.transaction('test-2'));

      await complete(tester);

      expect(find.text('Transaction Details'), findsOneWidget);
      expect(find.text('Skip for now'), findsNothing);
      expect(find.text('PRICE RECORD'), findsNothing);
    });

    testWidgets('a pending transaction cannot get a price record yet', (
      tester,
    ) async {
      final harness = _Harness();
      final id = await pendingCarRegistration(harness);
      await harness.start(tester);

      await harness.go(tester, AppRoutes.officePriceRecord(id));

      expect(
        find.text(
          'Only completed private car registrations and ownership '
          'transfers get a price record.',
        ),
        findsOneWidget,
      );
    });
  });
}
