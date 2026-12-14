import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/price_records/domain/price_record.dart';
import 'package:my_office/features/price_records/domain/price_record_choices.dart';
import 'package:my_office/features/price_records/domain/price_record_draft.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

final _today = DateTime(2026, 12, 14, 10);

PriceRecordDraft _draft({
  CarMake make = CarMake.toyota,
  String? makeOther,
  RegistrationStatus status = RegistrationStatus.newImport,
  int? entryYear = 2024,
  DateTime? lastRegistrationDate,
}) {
  return PriceRecordDraft(
    make: make,
    makeOther: makeOther,
    model: '  COROLLA   CROSS ',
    year: 2023,
    cylinders: CylinderCount.four,
    bodyType: BodyType.suv,
    fullOption: true,
    registrationStatus: status,
    entryYear: entryYear,
    lastRegistrationDate: lastRegistrationDate,
    priceUsd: 21500,
    dateRegistered: DateTime(2026, 12, 14, 12),
  );
}

void main() {
  group('locked keys', () {
    test('makes keep their keys, in alphabetical order, with other last', () {
      final keys = CarMake.values.map((m) => m.key).toList();
      expect(keys.last, 'other');
      expect(
        keys,
        containsAll([
          'isuzu',
          'seat',
          'daihatsu',
          'chrysler',
          'haval',
          'greatWall',
          'changan',
          'jetour',
          'alfaRomeo',
          'lincoln',
          'toyota',
          'mercedesBenz',
          'landRover',
        ]),
      );
      final labels = CarMake.values.map((m) => m.label).toList();
      final withoutOther = labels.sublist(0, labels.length - 1);
      expect(withoutOther, [...withoutOther]..sort());
      expect(CarMake.other.label, 'OTHER');
    });

    test('cylinders store Electric as its own value, never 0', () {
      expect(CylinderCount.values.map((c) => c.key), [
        '3',
        '4',
        '5',
        '6',
        '8',
        '10',
        '12',
        'electric',
      ]);
    });

    test('body types match the Nafaa papers, OTHER in capitals', () {
      expect(BodyType.values.map((b) => b.key), [
        'sedan',
        'suv',
        'pickup',
        'hatchback',
        'coupe',
        'van',
        'other',
      ]);
      expect(
        BodyType.values.map((b) => b.label),
        everyElement(
          predicate<String>((label) => label == label.toUpperCase()),
        ),
      );
    });

    test('registration status and source keys', () {
      expect(RegistrationStatus.values.map((s) => s.key), [
        'newImport',
        'alreadyRegistered',
      ]);
      expect(PriceRecordSource.values.map((s) => s.key), [
        'office',
        'external',
      ]);
    });

    test('unknown keys throw instead of guessing', () {
      expect(() => CarMake.fromKey('trabant'), throwsFormatException);
      expect(() => CylinderCount.fromKey('0'), throwsFormatException);
      expect(() => BodyType.fromKey('limo'), throwsFormatException);
    });
  });

  group('PriceRecord map conversion', () {
    PriceRecord record({String? makeOther, CarMake make = CarMake.toyota}) {
      return PriceRecord(
        id: 'rec-1',
        make: make,
        makeOther: makeOther,
        model: 'COROLLA',
        year: 2019,
        cylinders: CylinderCount.electric,
        bodyType: BodyType.sedan,
        fullOption: false,
        registrationStatus: RegistrationStatus.alreadyRegistered,
        lastRegistrationDate: DateTime.utc(2023, 3, 1, 12),
        priceUsd: 9800,
        dateRegistered: DateTime.utc(2026, 12, 14, 10),
        source: PriceRecordSource.external,
        createdBy: 'staff-uid',
        createdAt: DateTime.utc(2026, 12, 14, 10),
        updatedAt: DateTime.utc(2026, 12, 14, 10),
      );
    }

    test('round-trips through toMap and fromMap', () {
      final original = record();

      final copy = PriceRecord.fromMap('rec-1', original.toMap());

      expect(copy.toMap(), original.toMap());
      expect(copy.cylinders, CylinderCount.electric);
      expect(original.toMap()['cylinders'], 'electric');
    });

    test('has no personal data fields', () {
      expect(record().toMap().keys.toSet(), {
        'make',
        'makeOther',
        'model',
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
    });

    test('makeName shows the typed name for OTHER', () {
      expect(record().makeName, 'TOYOTA');
      expect(
        record(make: CarMake.other, makeOther: 'PROTON').makeName,
        'PROTON',
      );
    });
  });

  group('PriceRecordDraft.cleaned', () {
    test('tidies the model text', () {
      expect(_draft().cleaned().model, 'COROLLA CROSS');
    });

    test('keeps the make name only for OTHER', () {
      expect(
        _draft(make: CarMake.other, makeOther: '  PROTON ').cleaned().makeOther,
        'PROTON',
      );
      expect(_draft(makeOther: 'PROTON').cleaned().makeOther, isNull);
    });

    test('keeps exactly the date that matches the status', () {
      final newImport = _draft(
        entryYear: 2024,
        lastRegistrationDate: DateTime(2024, 1, 1),
      ).cleaned();
      expect(newImport.entryYear, 2024);
      expect(newImport.lastRegistrationDate, isNull);

      final registered = _draft(
        status: RegistrationStatus.alreadyRegistered,
        entryYear: 2024,
        lastRegistrationDate: DateTime(2024, 1, 1, 12),
      ).cleaned();
      expect(registered.entryYear, isNull);
      expect(registered.lastRegistrationDate, isNotNull);
    });
  });

  group('validation', () {
    test('car text must be English letters and numbers', () {
      String? check(String text) => validateCarText(
        text,
        emptyMessage: 'Enter the model',
        maxLength: maxModelLength,
      );
      expect(check('LAND CRUISER 4.0'), isNull);
      expect(check('CX-5'), isNull);
      expect(check(''), 'Enter the model');
      expect(check('كورولا'), isNotNull);
      expect(check('A' * 41), isNotNull);
    });

    test('manufacturing year runs from 1950 to next year', () {
      expect(validateManufacturingYear(1950, today: _today), isNull);
      expect(validateManufacturingYear(2027, today: _today), isNull);
      expect(validateManufacturingYear(1949, today: _today), isNotNull);
      expect(validateManufacturingYear(2028, today: _today), isNotNull);
      expect(validateManufacturingYear(null, today: _today), isNotNull);
    });

    test('entry year is at least the manufacturing year minus one', () {
      expect(
        validateEntryYear(2022, manufacturingYear: 2023, today: _today),
        isNull,
      );
      expect(
        validateEntryYear(2021, manufacturingYear: 2023, today: _today),
        isNotNull,
      );
      expect(
        validateEntryYear(2027, manufacturingYear: 2023, today: _today),
        isNotNull,
      );
    });

    test(
      'last registration date: year at least model year minus one, not future',
      () {
        expect(
          validateLastRegistrationDate(
            DateTime(2022, 6, 1),
            manufacturingYear: 2023,
            today: _today,
          ),
          isNull,
        );
        expect(
          validateLastRegistrationDate(
            DateTime(2021, 12, 31),
            manufacturingYear: 2023,
            today: _today,
          ),
          isNotNull,
        );
        expect(
          validateLastRegistrationDate(
            DateTime(2026, 12, 15),
            manufacturingYear: 2023,
            today: _today,
          ),
          isNotNull,
        );
      },
    );

    test('price is a whole number from 1 to 1,000,000', () {
      expect(validatePriceUsd(1), isNull);
      expect(validatePriceUsd(1000000), isNull);
      expect(validatePriceUsd(0), isNotNull);
      expect(validatePriceUsd(1000001), isNotNull);
      expect(validatePriceUsd(null), isNotNull);
    });

    test('unusual prices ask for confirmation', () {
      expect(priceNeedsConfirmation(499), isTrue);
      expect(priceNeedsConfirmation(500), isFalse);
      expect(priceNeedsConfirmation(150000), isFalse);
      expect(priceNeedsConfirmation(150001), isTrue);
    });
  });

  test('only private car registrations and ownership transfers qualify', () {
    expect(
      isEligibleForPriceRecord(TransactionType.privateCarRegistration),
      isTrue,
    );
    expect(
      isEligibleForPriceRecord(TransactionType.privateCarOwnershipTransfer),
      isTrue,
    );
    expect(
      isEligibleForPriceRecord(TransactionType.publicTaxiRegistration),
      isFalse,
    );
    expect(isEligibleForPriceRecord(TransactionType.vehicleScrapping), isFalse);
  });

  group('car text with spaces', () {
    test('model and make names may contain spaces', () {
      for (final text in ['318 I', 'LAND CRUISER', 'C 200', 'GREAT WALL']) {
        expect(
          validateCarText(
            text,
            emptyMessage: 'Enter the model',
            maxLength: maxModelLength,
          ),
          isNull,
          reason: text,
        );
      }
    });

    test('the displayed text keeps its spaces, tidied', () {
      expect(tidyCarText('  318   I '), '318 I');
      expect(tidyCarText('C 200'), 'C 200');
    });
  });

  group('carTextKey', () {
    test('ignores spaces, dashes and dots, and case', () {
      for (final variant in [
        '318 I',
        '318I',
        '318-I',
        '318.I',
        ' 318  i ',
        '318 - i',
      ]) {
        expect(carTextKey(variant), '318i', reason: variant);
      }
    });

    test('common spellings of the same model get the same key', () {
      expect(carTextKey('LAND CRUISER'), carTextKey('LANDCRUISER'));
      expect(carTextKey('C 200'), carTextKey('C200'));
      expect(carTextKey('CX-5'), carTextKey('CX5'));
      expect(carTextKey('E-CLASS'), 'eclass');
    });

    test('keeps other characters, so different models stay different', () {
      expect(carTextKey('A/C'), 'a/c');
      expect(carTextKey('320'), isNot(carTextKey('328')));
    });
  });
}
