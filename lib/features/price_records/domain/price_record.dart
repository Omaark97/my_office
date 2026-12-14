import '../../transactions/domain/map_reading.dart';
import 'price_record_choices.dart';

class PriceRecord {
  PriceRecord({
    required this.id,
    required this.make,
    this.makeOther,
    required this.model,
    required this.year,
    required this.cylinders,
    required this.bodyType,
    required this.fullOption,
    required this.registrationStatus,
    this.entryYear,
    DateTime? lastRegistrationDate,
    required this.priceUsd,
    required DateTime dateRegistered,
    required this.source,
    this.transactionId,
    required this.createdBy,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : lastRegistrationDate = lastRegistrationDate?.toUtc(),
       dateRegistered = dateRegistered.toUtc(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  final String id;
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
  final PriceRecordSource source;
  final String? transactionId;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get makeName => make == CarMake.other ? (makeOther ?? '') : make.label;

  Map<String, dynamic> toMap() {
    return {
      'make': make.key,
      'makeOther': makeOther,
      'model': model,
      'year': year,
      'cylinders': cylinders.key,
      'bodyType': bodyType.key,
      'fullOption': fullOption,
      'registrationStatus': registrationStatus.key,
      'entryYear': entryYear,
      'lastRegistrationDate': lastRegistrationDate,
      'priceUsd': priceUsd,
      'dateRegistered': dateRegistered,
      'source': source.key,
      'transactionId': transactionId,
      'createdBy': createdBy,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory PriceRecord.fromMap(String id, Map<String, dynamic> map) {
    return PriceRecord(
      id: id,
      make: CarMake.fromKey(readString(map, 'make')),
      makeOther: readOptionalString(map, 'makeOther'),
      model: readString(map, 'model'),
      year: readInt(map, 'year'),
      cylinders: CylinderCount.fromKey(readString(map, 'cylinders')),
      bodyType: BodyType.fromKey(readString(map, 'bodyType')),
      fullOption: readBool(map, 'fullOption'),
      registrationStatus: RegistrationStatus.fromKey(
        readString(map, 'registrationStatus'),
      ),
      entryYear: readOptionalInt(map, 'entryYear'),
      lastRegistrationDate: readOptionalDate(map, 'lastRegistrationDate'),
      priceUsd: readInt(map, 'priceUsd'),
      dateRegistered: readDate(map, 'dateRegistered'),
      source: PriceRecordSource.fromKey(readString(map, 'source')),
      transactionId: readOptionalString(map, 'transactionId'),
      createdBy: readString(map, 'createdBy'),
      createdAt: readDate(map, 'createdAt'),
      updatedAt: readDate(map, 'updatedAt'),
    );
  }
}
