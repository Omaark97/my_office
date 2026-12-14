import '../../transactions/domain/transaction_type.dart';
import 'price_record_choices.dart';

const earliestManufacturingYear = 1950;
const maxPriceUsd = 1000000;
const lowPriceWarningUsd = 500;
const highPriceWarningUsd = 150000;
const maxModelLength = 40;
const maxMakeOtherLength = 30;

final _englishCarText = RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ./&()+-]*$');
final _whitespaceRun = RegExp(r'\s+');
final _ignoredInCarTextKey = RegExp(r'[\s.-]');

bool isEligibleForPriceRecord(TransactionType type) {
  return type == TransactionType.privateCarRegistration ||
      type == TransactionType.privateCarOwnershipTransfer;
}

String tidyCarText(String text) => text.trim().replaceAll(_whitespaceRun, ' ');

String carTextKey(String text) =>
    text.toLowerCase().replaceAll(_ignoredInCarTextKey, '');

bool priceNeedsConfirmation(int priceUsd) {
  return priceUsd < lowPriceWarningUsd || priceUsd > highPriceWarningUsd;
}

int latestManufacturingYear(DateTime today) => today.year + 1;

String? validateCarText(
  String? text, {
  required String emptyMessage,
  required int maxLength,
}) {
  final tidy = tidyCarText(text ?? '');
  if (tidy.isEmpty) return emptyMessage;
  if (tidy.length > maxLength) return 'Use at most $maxLength characters';
  if (!_englishCarText.hasMatch(tidy)) {
    return 'Use English letters and numbers, as on the papers';
  }
  return null;
}

String? validateManufacturingYear(int? year, {required DateTime today}) {
  if (year == null) return 'Enter the manufacturing year';
  final latest = latestManufacturingYear(today);
  if (year < earliestManufacturingYear || year > latest) {
    return 'Use a year from $earliestManufacturingYear to $latest';
  }
  return null;
}

String? validateEntryYear(
  int? entryYear, {
  required int? manufacturingYear,
  required DateTime today,
}) {
  if (entryYear == null) return 'Enter the entry year';
  final earliest = manufacturingYear == null
      ? earliestManufacturingYear
      : manufacturingYear - 1;
  if (entryYear < earliest || entryYear > today.year) {
    return 'Use a year from $earliest to ${today.year}';
  }
  return null;
}

String? validateLastRegistrationDate(
  DateTime? date, {
  required int? manufacturingYear,
  required DateTime today,
}) {
  if (date == null) return 'Choose the last registration date';
  final local = date.toLocal();
  if (manufacturingYear != null && local.year < manufacturingYear - 1) {
    return 'Must be ${manufacturingYear - 1} or later';
  }
  if (DateTime(
    local.year,
    local.month,
    local.day,
  ).isAfter(DateTime(today.year, today.month, today.day))) {
    return 'Cannot be in the future';
  }
  return null;
}

String? validatePriceUsd(int? priceUsd) {
  if (priceUsd == null) return 'Enter the price in USD';
  if (priceUsd < 1 || priceUsd > maxPriceUsd) {
    return 'Use a price from 1 to 1,000,000 USD';
  }
  return null;
}

class PriceRecordDraft {
  const PriceRecordDraft({
    required this.make,
    this.makeOther,
    required this.model,
    required this.year,
    required this.cylinders,
    required this.bodyType,
    required this.fullOption,
    required this.registrationStatus,
    this.entryYear,
    this.lastRegistrationDate,
    required this.priceUsd,
    required this.dateRegistered,
  });

  final CarMake make;
  final String? makeOther;
  final String model;
  final int year;
  final CylinderCount cylinders;
  final BodyType bodyType;
  final bool fullOption;
  final RegistrationStatus registrationStatus;
  final int? entryYear;
  final DateTime? lastRegistrationDate;
  final int priceUsd;
  final DateTime dateRegistered;

  bool get isNewImport => registrationStatus == RegistrationStatus.newImport;

  PriceRecordDraft cleaned() {
    final otherName = makeOther == null ? null : tidyCarText(makeOther!);
    return PriceRecordDraft(
      make: make,
      makeOther: make == CarMake.other ? otherName : null,
      model: tidyCarText(model),
      year: year,
      cylinders: cylinders,
      bodyType: bodyType,
      fullOption: fullOption,
      registrationStatus: registrationStatus,
      entryYear: isNewImport ? entryYear : null,
      lastRegistrationDate: isNewImport ? null : lastRegistrationDate?.toUtc(),
      priceUsd: priceUsd,
      dateRegistered: dateRegistered.toUtc(),
    );
  }
}
