import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/domain/client_name_words.dart';

void main() {
  group('searchWordsOf', () {
    test('normalizes and splits on spaces, dashes and punctuation', () {
      expect(searchWordsOf('  El-Khatib,  TEST.user '), [
        'el',
        'khatib',
        'test',
        'user',
      ]);
      expect(searchWordsOf('أَحمد، مصطفى'), ['احمد', 'مصطفي']);
    });

    test('cuts very long words to the maximum search length', () {
      expect(
        searchWordsOf('Testuserwithaverylongname').single,
        hasLength(maxSearchWordLength),
      );
    });

    test('gives no words for blank or punctuation-only text', () {
      expect(searchWordsOf(''), isEmpty);
      expect(searchWordsOf(' -- . '), isEmpty);
    });
  });

  group('clientNameWords', () {
    test('holds every beginning of every word', () {
      final words = clientNameWords('أحمد مصطفى');

      for (final prefix in ['ا', 'اح', 'احمد', 'م', 'مصط', 'مصطفي']) {
        expect(words, contains(prefix), reason: prefix);
      }
    });

    test('has no duplicates', () {
      final words = clientNameWords('Test Test Tester');

      expect(words.toSet(), hasLength(words.length));
    });

    test('a 100-character name stays within the limit', () {
      final name = List.filled(20, 'Abcd').join(' ');
      final longWords = List.filled(10, 'Alexandrinos').join(' ');

      expect(clientNameWords(name).length, lessThanOrEqualTo(200));
      expect(
        clientNameWords(longWords.substring(0, 100)).length,
        lessThanOrEqualTo(maxClientNameWords),
      );
    });
  });

  group('clientNameMatches', () {
    bool matches(String name, String query) =>
        clientNameMatches(name, searchWordsOf(query));

    test('a family name finds the full name', () {
      expect(matches('أحمد مصطفى', 'مصطفي'), isTrue);
      expect(matches('أحمد مصطفى', 'مصط'), isTrue);
      expect(matches('Test User 1', 'user'), isTrue);
    });

    test('several query words must all match, in any order', () {
      expect(matches('أحمد مصطفى', 'مصطفى أحمد'), isTrue);
      expect(matches('أحمد مصطفى', 'احمد علي'), isFalse);
    });

    test('only the beginning of a word matches', () {
      expect(matches('Test User 1', 'ser'), isFalse);
      expect(matches('أحمد مصطفى', 'طفي'), isFalse);
    });

    test('Arabic spelling variants match', () {
      expect(matches('أحمد', 'احمد'), isTrue);
      expect(matches('مصطفى', 'مصطفي'), isTrue);
      expect(matches('مُحَمَّد', 'محمد'), isTrue);
    });

    test('"خطيب" finds "الخطيب", and "الخطيب" still finds itself', () {
      expect(matches('أحمد الخطيب', 'خطيب'), isTrue);
      expect(matches('أحمد الخطيب', 'خط'), isTrue);
      expect(matches('أحمد الخطيب', 'الخطيب'), isTrue);
    });

    test(
      '"Khatib" finds "El Khatib", "El-Khatib", "Elkhatib" and "Al-Khatib"',
      () {
        for (final name in ['El Khatib', 'El-Khatib', 'Elkhatib', 'Alkhatib']) {
          expect(matches(name, 'Khatib'), isTrue, reason: name);
          expect(matches(name, 'kha'), isTrue, reason: name);
        }
      },
    );

    test('short words starting with el or al are not cut', () {
      expect(clientNameWords('Eli'), isNot(contains('i')));
      expect(clientNameWords('Alan'), isNot(contains('an')));
      expect(clientNameWords('الي'), isNot(contains('ي')));
    });

    test('an empty query matches nothing in particular', () {
      expect(clientNameMatches('Test User 1', const []), isTrue);
    });
  });

  test('longestSearchWord picks the most specific word', () {
    expect(longestSearchWord(['el', 'khatib', 'ab']), 'khatib');
    expect(longestSearchWord(const []), isNull);
  });

  test('gives the same words as the migration script', () {
    final cases =
        jsonDecode(
              File(
                'tool/migrate_client_name_words/client_name_words_cases.json',
              ).readAsStringSync(),
            )
            as List<dynamic>;

    expect(cases, hasLength(greaterThan(10)));
    for (final entry in cases.cast<Map<String, dynamic>>()) {
      expect(
        clientNameWords(entry['name'] as String),
        (entry['words'] as List<dynamic>).cast<String>(),
        reason: entry['name'] as String,
      );
    }
  });
}
