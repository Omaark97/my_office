import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/price_records/data/firestore_price_record_repository.dart';
import 'package:my_office/features/price_records/data/in_memory_price_record_repository.dart';
import 'package:my_office/features/price_records/data/price_record_repository.dart';
import 'package:my_office/features/price_records/domain/price_record_choices.dart';
import 'package:my_office/features/price_records/domain/price_record_draft.dart';

PriceRecordDraft draft({
  CarMake make = CarMake.toyota,
  String? makeOther,
  String model = 'COROLLA',
  int priceUsd = 12500,
}) {
  return PriceRecordDraft(
    make: make,
    makeOther: makeOther,
    model: model,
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
  void sharedTests(String name, PriceRecordRepository Function() create) {
    group(name, () {
      late PriceRecordRepository repository;

      setUp(() => repository = create());

      test('an external record gets its own id and source', () async {
        final id = await repository.createRecord(
          draft(),
          createdBy: 'staff-uid',
        );

        final saved = await repository.getRecord(id);
        expect(saved!.source, PriceRecordSource.external);
        expect(saved.transactionId, isNull);
        expect(saved.createdBy, 'staff-uid');
      });

      test('an office record uses the transaction id as its id', () async {
        final id = await repository.createRecord(
          draft(),
          createdBy: 'staff-uid',
          transactionId: 'tx-7',
        );

        expect(id, 'tx-7');
        final saved = await repository.getRecord('tx-7');
        expect(saved!.source, PriceRecordSource.office);
        expect(saved.transactionId, 'tx-7');
      });

      test('a correction keeps who created it and the source', () async {
        final id = await repository.createRecord(
          draft(),
          createdBy: 'staff-uid',
          transactionId: 'tx-8',
        );

        await repository.updateRecord(
          id,
          draft(priceUsd: 14000, model: 'CAMRY'),
        );

        final saved = await repository.getRecord(id);
        expect(saved!.priceUsd, 14000);
        expect(saved.model, 'CAMRY');
        expect(saved.createdBy, 'staff-uid');
        expect(saved.source, PriceRecordSource.office);
        expect(saved.transactionId, 'tx-8');
      });

      test('a record can be deleted', () async {
        final id = await repository.createRecord(
          draft(),
          createdBy: 'staff-uid',
        );

        await repository.deleteRecord(id);

        expect(await repository.getRecord(id), isNull);
      });

      test('model suggestions are the distinct models of that make', () async {
        for (final model in ['COROLLA', 'corolla ', 'CAMRY', 'LAND CRUISER']) {
          await repository.createRecord(
            draft(model: model),
            createdBy: 'staff-uid',
          );
        }
        await repository.createRecord(
          draft(make: CarMake.nissan, model: 'SUNNY'),
          createdBy: 'staff-uid',
        );

        expect(await repository.modelSuggestions(CarMake.toyota), [
          'CAMRY',
          'COROLLA',
          'LAND CRUISER',
        ]);
        expect(await repository.modelSuggestions(CarMake.kia), isEmpty);
      });

      test('suggestions treat 318 I, 318I and 318-I as one model', () async {
        for (final model in ['318 I', '318I', '318-I', '320 I']) {
          await repository.createRecord(
            draft(make: CarMake.bmw, model: model),
            createdBy: 'staff-uid',
          );
        }

        final suggestions = await repository.modelSuggestions(CarMake.bmw);

        expect(suggestions, hasLength(2));
        expect(suggestions.last, '320 I');
      });

      test('the list shows at most one page', () async {
        for (var i = 0; i < priceRecordPageSize + 3; i++) {
          await repository.createRecord(draft(), createdBy: 'staff-uid');
        }

        expect(await repository.getRecords(), hasLength(priceRecordPageSize));
      });
    });
  }

  sharedTests(
    'FirestorePriceRecordRepository',
    () => FirestorePriceRecordRepository(firestore: FakeFirebaseFirestore()),
  );
  sharedTests(
    'InMemoryPriceRecordRepository',
    InMemoryPriceRecordRepository.new,
  );

  test('Firestore ids for external records look like Firestore ids', () async {
    final repository = FirestorePriceRecordRepository(
      firestore: FakeFirebaseFirestore(),
    );

    final id = await repository.createRecord(draft(), createdBy: 'staff-uid');

    expect(id, matches(RegExp(r'^[A-Za-z0-9]{20}$')));
  });

  test('the in-memory list is newest first', () async {
    var now = DateTime.utc(2026, 12, 1);
    final repository = InMemoryPriceRecordRepository(clock: () => now);
    final older = await repository.createRecord(
      draft(),
      createdBy: 'staff-uid',
    );
    now = DateTime.utc(2026, 12, 2);
    final newer = await repository.createRecord(
      draft(),
      createdBy: 'staff-uid',
    );

    expect((await repository.getRecords()).map((r) => r.id), [newer, older]);
  });
}
