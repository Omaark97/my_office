import '../domain/price_record.dart';
import '../../transactions/presentation/formatters.dart';

String formatUsd(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    final fromEnd = digits.length - index;
    buffer.write(digits[index]);
    if (fromEnd > 1 && fromEnd % 3 == 1) buffer.write(',');
  }
  return '\$$buffer';
}

String priceRecordTitle(PriceRecord record) {
  return '${record.makeName} ${record.model} ${record.year}';
}

String priceRecordSubtitle(PriceRecord record) {
  return '${formatUsd(record.priceUsd)} · '
      '${formatDate(record.dateRegistered)} · '
      '${record.source.label}';
}
