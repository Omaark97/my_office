import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/documents/domain/standalone_document.dart';
import 'package:my_office/features/price_records/domain/price_record_choices.dart';
import 'package:my_office/features/price_records/domain/price_record_draft.dart';
import 'package:my_office/features/transactions/domain/client_name_words.dart';
import 'package:my_office/features/transactions/domain/document_category.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

List<String> _keysListedInRulesFunction(String rules, String functionName) {
  final body = RegExp(
    'function $functionName\\(\\) \\{\\s*return \\[([^\\]]*)\\]',
  ).firstMatch(rules);
  if (body == null) {
    throw StateError('firestore.rules has no $functionName() list');
  }
  return [for (final key in RegExp("'([^']+)'").allMatches(body[1]!)) key[1]!];
}

void main() {
  final rules = File('firestore.rules').readAsStringSync();

  void expectSameKeys(String functionName, Iterable<String> dartKeys) {
    expect(
      _keysListedInRulesFunction(rules, functionName),
      dartKeys.toList(),
      reason: '$functionName() in firestore.rules must match the Dart list',
    );
  }

  test('the rules allow exactly the TransactionType keys', () {
    expectSameKeys(
      'transactionTypes',
      TransactionType.values.map((type) => type.key),
    );
  });

  test('the rules allow exactly the DocumentCategory keys', () {
    expectSameKeys(
      'documentCategories',
      DocumentCategory.values.map((category) => category.key),
    );
  });

  test('the rules allow exactly the price record choices', () {
    expectSameKeys('carMakes', CarMake.values.map((make) => make.key));
    expectSameKeys(
      'cylinderCounts',
      CylinderCount.values.map((cylinders) => cylinders.key),
    );
    expectSameKeys('bodyTypes', BodyType.values.map((body) => body.key));
    expectSameKeys(
      'registrationStatuses',
      RegistrationStatus.values.map((status) => status.key),
    );
    expectSameKeys(
      'priceRecordSources',
      PriceRecordSource.values.map((source) => source.key),
    );
  });

  test(
    'the rules and the app agree on which transactions get a price record',
    () {
      expectSameKeys('priceRecordTransactionTypes', [
        for (final type in TransactionType.values)
          if (isEligibleForPriceRecord(type)) type.key,
      ]);
    },
  );

  test('the rules allow as many client name words as the app writes', () {
    final limit = RegExp(
      r'function maxClientNameWords\(\) \{\s*return (\d+);',
    ).firstMatch(rules);

    expect(limit, isNotNull);
    expect(int.parse(limit![1]!), maxClientNameWords);
  });

  test('the rules use the same standalone document limits as the app', () {
    int limitIn(String functionName) {
      final match = RegExp(
        'function $functionName\\(\\) \\{\\s*return (\\d+);',
      ).firstMatch(rules);
      expect(match, isNotNull, reason: functionName);
      return int.parse(match![1]!);
    }

    expect(
      limitIn('maxStandaloneClientNameLength'),
      maxStandaloneClientNameLength,
    );
    expect(limitIn('maxStandaloneNoteLength'), maxStandaloneNoteLength);
  });
}
