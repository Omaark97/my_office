import 'package:flutter_test/flutter_test.dart';
import 'package:my_office/features/transactions/domain/transaction.dart';
import 'package:my_office/features/transactions/domain/transaction_search.dart';
import 'package:my_office/features/transactions/domain/transaction_status.dart';
import 'package:my_office/features/transactions/domain/transaction_type.dart';

Transaction _transaction({
  String clientName = 'Test User 1',
  TransactionType type = TransactionType.other,
  TransactionStatus status = TransactionStatus.pending,
  DateTime? dateReceived,
}) {
  final received = dateReceived ?? DateTime(2026, 12, 5, 12).toUtc();
  return Transaction(
    id: 'test-1',
    type: type,
    clientName: clientName,
    status: status,
    dateReceived: received,
    createdBy: 'staff-uid',
    createdAt: received,
    updatedAt: received,
  );
}

void main() {
  test('an empty search has no filters and matches everything', () {
    const search = TransactionSearch(clientName: '  - ');

    expect(search.hasFilters, isFalse);
    expect(search.matches(_transaction()), isTrue);
  });

  test('each filter counts as a filter', () {
    expect(const TransactionSearch(clientName: 'test').hasFilters, isTrue);
    expect(
      const TransactionSearch(type: TransactionType.other).hasFilters,
      isTrue,
    );
    expect(
      const TransactionSearch(status: TransactionStatus.pending).hasFilters,
      isTrue,
    );
    expect(TransactionSearch(toDay: DateTime(2026, 12, 1)).hasFilters, isTrue);
  });

  test('the date range runs from the start of the first day '
      'to the end of the last day, local time', () {
    final search = TransactionSearch(
      fromDay: DateTime(2026, 12, 1, 15),
      toDay: DateTime(2026, 12, 5, 9),
    );

    expect(search.receivedFrom, DateTime(2026, 12, 1).toUtc());
    expect(search.receivedBefore, DateTime(2026, 12, 6).toUtc());
    expect(
      search.matches(_transaction(dateReceived: DateTime(2026, 12, 1).toUtc())),
      isTrue,
    );
    expect(
      search.matches(
        _transaction(dateReceived: DateTime(2026, 12, 5, 23, 59).toUtc()),
      ),
      isTrue,
    );
    expect(
      search.matches(_transaction(dateReceived: DateTime(2026, 12, 6).toUtc())),
      isFalse,
    );
    expect(
      search.matches(
        _transaction(dateReceived: DateTime(2026, 11, 30, 23, 59).toUtc()),
      ),
      isFalse,
    );
  });

  test('type, status and name must all match', () {
    final search = const TransactionSearch(
      clientName: 'user',
      type: TransactionType.lienRelease,
      status: TransactionStatus.completed,
    );

    expect(
      search.matches(
        _transaction(
          type: TransactionType.lienRelease,
          status: TransactionStatus.completed,
        ),
      ),
      isTrue,
    );
    expect(
      search.matches(_transaction(type: TransactionType.lienRelease)),
      isFalse,
    );
    expect(
      search.matches(
        _transaction(
          clientName: 'Other Person',
          type: TransactionType.lienRelease,
          status: TransactionStatus.completed,
        ),
      ),
      isFalse,
    );
  });

  test('changing one filter keeps the others, and null clears it', () {
    final search = TransactionSearch(
      clientName: 'test',
      type: TransactionType.other,
      status: TransactionStatus.pending,
      fromDay: DateTime(2026, 12, 1),
      toDay: DateTime(2026, 12, 5),
    );

    final withoutType = search.withType(null);
    expect(withoutType.type, isNull);
    expect(withoutType.status, TransactionStatus.pending);
    expect(withoutType.clientName, 'test');
    expect(withoutType.fromDay, DateTime(2026, 12, 1));

    final withoutDays = search.withDays(null, null);
    expect(withoutDays.fromDay, isNull);
    expect(withoutDays.toDay, isNull);
    expect(withoutDays.type, TransactionType.other);

    expect(search.withClientName('other').clientName, 'other');
    expect(
      search.withStatus(TransactionStatus.completed).status,
      TransactionStatus.completed,
    );
  });
}
