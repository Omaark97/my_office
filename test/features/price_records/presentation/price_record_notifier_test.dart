import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/auth/presentation/auth_providers.dart';
import 'package:my_office/features/price_records/data/in_memory_price_record_repository.dart';
import 'package:my_office/features/price_records/domain/price_record_choices.dart';
import 'package:my_office/features/price_records/domain/price_record_draft.dart';
import 'package:my_office/features/price_records/presentation/price_record_providers.dart';
import 'package:my_office/features/transactions/data/in_memory_transaction_repository.dart';
import 'package:my_office/features/transactions/domain/transaction_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';
import 'package:my_office/features/transactions/presentation/transaction_providers.dart';

PriceRecordDraft _draft({int priceUsd = 12500, String model = 'COROLLA'}) {
  return PriceRecordDraft(
    make: CarMake.toyota,
    model: '  $model ',
    year: 2019,
    cylinders: CylinderCount.four,
    bodyType: BodyType.sedan,
    fullOption: true,
    registrationStatus: RegistrationStatus.newImport,
    entryYear: 2020,
    priceUsd: priceUsd,
    dateRegistered: DateTime.utc(2026, 12, 14, 10),
  );
}

void main() {
  late InMemoryTransactionRepository transactions;
  late InMemoryPriceRecordRepository records;
  late ProviderContainer container;

  ProviderContainer containerFor({String? signedInUid = 'staff-uid'}) {
    final created = ProviderContainer.test(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(transactions),
        priceRecordRepositoryProvider.overrideWithValue(records),
        currentUserIdProvider.overrideWithValue(signedInUid),
      ],
    );
    created.listen(priceRecordListProvider, (_, _) {});
    return created;
  }

  setUp(() async {
    transactions = InMemoryTransactionRepository();
    await transactions.updateStatus('test-4', TransactionStatus.completed);
    records = InMemoryPriceRecordRepository();
    container = containerFor();
  });

  PriceRecordListNotifier notifier() =>
      container.read(priceRecordListProvider.notifier);

  test('adds an external record, cleaned, for the signed-in user', () async {
    final id = await notifier().addRecord(_draft());

    final saved = await records.getRecord(id);
    expect(saved!.source, PriceRecordSource.external);
    expect(saved.model, 'COROLLA');
    expect(saved.createdBy, 'staff-uid');
    expect(
      (await container.read(priceRecordListProvider.future)).single.id,
      id,
    );
  });

  test('adds an office record under the completed transaction id', () async {
    final id = await notifier().addRecord(_draft(), transactionId: 'test-4');

    expect(id, 'test-4');
    expect(
      (await records.getRecord('test-4'))!.source,
      PriceRecordSource.office,
    );
  });

  test(
    'refuses an office record for a non-eligible transaction type',
    () async {
      await expectLater(
        notifier().addRecord(_draft(), transactionId: 'test-1'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Only private car'),
          ),
        ),
      );
    },
  );

  test(
    'refuses an office record before the transaction is completed',
    () async {
      final pendingCarId = await transactions.createTransaction(
        TransactionDraft(
          type: TransactionType.privateCarRegistration,
          clientName: 'Test User 6',
          dateReceived: DateTime.utc(2026, 12, 1, 12),
        ),
        createdBy: 'staff-uid',
      );

      await expectLater(
        notifier().addRecord(_draft(), transactionId: pendingCarId),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Complete the transaction'),
          ),
        ),
      );
    },
  );

  test('refuses a second office record for the same transaction', () async {
    await notifier().addRecord(_draft(), transactionId: 'test-4');

    await expectLater(
      notifier().addRecord(_draft(), transactionId: 'test-4'),
      throwsStateError,
    );
  });

  test('refuses when nobody is signed in', () async {
    container = containerFor(signedInUid: null);

    await expectLater(notifier().addRecord(_draft()), throwsStateError);
  });

  test('corrects a record and refreshes it', () async {
    final id = await notifier().addRecord(_draft());
    await container.read(priceRecordProvider(id).future);

    await notifier().updateRecord(id, _draft(priceUsd: 14000, model: 'CAMRY'));

    final reloaded = await container.read(priceRecordProvider(id).future);
    expect(reloaded!.priceUsd, 14000);
    expect(reloaded.model, 'CAMRY');
  });

  test('deletes a record', () async {
    final id = await notifier().addRecord(_draft(), transactionId: 'test-4');
    await container.read(priceRecordProvider(id).future);

    await notifier().deleteRecord(id);

    expect(await container.read(priceRecordProvider(id).future), isNull);
    expect(await container.read(priceRecordListProvider.future), isEmpty);
  });

  test('model suggestions come from records of that make', () async {
    await notifier().addRecord(_draft(model: 'COROLLA'));
    await notifier().addRecord(_draft(model: 'CAMRY'));

    expect(
      await container.read(modelSuggestionsProvider(CarMake.toyota).future),
      ['CAMRY', 'COROLLA'],
    );
  });
}
