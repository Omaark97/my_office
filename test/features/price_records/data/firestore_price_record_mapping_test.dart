import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/price_records/data/firestore_price_record_mapping.dart';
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
  group('Firestore mapping', () {
    test('a new record writes exactly the fields the rules allow', () {
      final data = newPriceRecordToFirestore(draft(), createdBy: 'staff-uid');

      expect(data.keys.toSet(), {
        'make',
        'makeOther',
        'makeOtherKey',
        'model',
        'modelKey',
        'year',
        'cylinders',
        'bodyType',
        'fullOption',
        'registrationStatus',
        'entryYear',
        'lastRegistrationDate',
        'priceUsd',
        'dateRegistered',
        'source',
        'transactionId',
        'createdBy',
        'createdAt',
        'updatedAt',
      });
      expect(data['createdAt'], FieldValue.serverTimestamp());
      expect(data['updatedAt'], FieldValue.serverTimestamp());
    });

    test('external records have no transaction, office records do', () {
      final external = newPriceRecordToFirestore(
        draft(),
        createdBy: 'staff-uid',
      );
      final office = newPriceRecordToFirestore(
        draft(),
        createdBy: 'staff-uid',
        transactionId: 'tx-1',
      );

      expect(external['source'], 'external');
      expect(external['transactionId'], isNull);
      expect(office['source'], 'office');
      expect(office['transactionId'], 'tx-1');
    });

    test('adds normalized keys for the model and an OTHER make', () {
      final data = newPriceRecordToFirestore(
        draft(
          make: CarMake.other,
          makeOther: 'Proton  SAGA',
          model: 'Persona  X',
        ),
        createdBy: 'staff-uid',
      );

      expect(data['make'], 'other');
      expect(data['makeOther'], 'Proton  SAGA');
      expect(data['makeOtherKey'], 'protonsaga');
      expect(data['modelKey'], 'personax');
    });

    test('a listed make has no make name or key', () {
      final data = newPriceRecordToFirestore(draft(), createdBy: 'staff-uid');

      expect(data['makeOther'], isNull);
      expect(data['makeOtherKey'], isNull);
    });

    test('a correction changes the details and updatedAt only', () {
      final data = priceRecordChangeToFirestore(draft(priceUsd: 13000));

      expect(data.containsKey('createdBy'), isFalse);
      expect(data.containsKey('createdAt'), isFalse);
      expect(data.containsKey('source'), isFalse);
      expect(data.containsKey('transactionId'), isFalse);
      expect(data['priceUsd'], 13000);
      expect(data['updatedAt'], FieldValue.serverTimestamp());
    });
  });

  test('318 I, 318I and 318-I share a key but keep their own text', () {
    final saved = [
      for (final model in ['318 I', '318I', '318-I'])
        newPriceRecordToFirestore(draft(model: model), createdBy: 'staff-uid'),
    ];

    expect(saved.map((data) => data['modelKey']).toSet(), {'318i'});
    expect(saved.map((data) => data['model']), ['318 I', '318I', '318-I']);
  });

  test('a make name with spaces keeps them and gets a compact key', () {
    final data = newPriceRecordToFirestore(
      draft(make: CarMake.other, makeOther: 'GREAT WALL MOTOR'),
      createdBy: 'staff-uid',
    );

    expect(data['makeOther'], 'GREAT WALL MOTOR');
    expect(data['makeOtherKey'], 'greatwallmotor');
  });
}
