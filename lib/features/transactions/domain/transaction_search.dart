import 'client_name_words.dart';
import 'transaction.dart';
import 'transaction_status.dart';
import 'transaction_type.dart';

class TransactionSearch {
  const TransactionSearch({
    this.clientName = '',
    this.type,
    this.status,
    this.fromDay,
    this.toDay,
  });

  final String clientName;
  final TransactionType? type;
  final TransactionStatus? status;
  final DateTime? fromDay;
  final DateTime? toDay;

  List<String> get nameWords => searchWordsOf(clientName);

  bool get hasFilters =>
      nameWords.isNotEmpty ||
      type != null ||
      status != null ||
      fromDay != null ||
      toDay != null;

  DateTime? get receivedFrom {
    final day = fromDay;
    return day == null ? null : DateTime(day.year, day.month, day.day).toUtc();
  }

  DateTime? get receivedBefore {
    final day = toDay;
    return day == null
        ? null
        : DateTime(day.year, day.month, day.day + 1).toUtc();
  }

  bool matches(Transaction transaction) {
    final from = receivedFrom;
    final before = receivedBefore;
    return (type == null || transaction.type == type) &&
        (status == null || transaction.status == status) &&
        (from == null || !transaction.dateReceived.isBefore(from)) &&
        (before == null || transaction.dateReceived.isBefore(before)) &&
        clientNameMatches(transaction.clientName, nameWords);
  }

  TransactionSearch withClientName(String clientName) =>
      _copy(clientName: clientName);

  TransactionSearch withType(TransactionType? type) => _copy(type: () => type);

  TransactionSearch withStatus(TransactionStatus? status) =>
      _copy(status: () => status);

  TransactionSearch withDays(DateTime? fromDay, DateTime? toDay) =>
      _copy(fromDay: () => fromDay, toDay: () => toDay);

  TransactionSearch _copy({
    String? clientName,
    TransactionType? Function()? type,
    TransactionStatus? Function()? status,
    DateTime? Function()? fromDay,
    DateTime? Function()? toDay,
  }) {
    return TransactionSearch(
      clientName: clientName ?? this.clientName,
      type: type == null ? this.type : type(),
      status: status == null ? this.status : status(),
      fromDay: fromDay == null ? this.fromDay : fromDay(),
      toDay: toDay == null ? this.toDay : toDay(),
    );
  }
}

class TransactionCursor {
  const TransactionCursor({required this.dateReceived, required this.id});

  final DateTime dateReceived;
  final String id;
}

class TransactionPage {
  const TransactionPage({required this.transactions, this.next});

  final List<Transaction> transactions;
  final TransactionCursor? next;

  bool get hasMore => next != null;
}
