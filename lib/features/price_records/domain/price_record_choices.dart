enum CarMake {
  alfaRomeo('alfaRomeo', 'ALFA ROMEO'),
  audi('audi', 'AUDI'),
  bmw('bmw', 'BMW'),
  byd('byd', 'BYD'),
  cadillac('cadillac', 'CADILLAC'),
  changan('changan', 'CHANGAN'),
  chery('chery', 'CHERY'),
  chevrolet('chevrolet', 'CHEVROLET'),
  chrysler('chrysler', 'CHRYSLER'),
  citroen('citroen', 'CITROEN'),
  daihatsu('daihatsu', 'DAIHATSU'),
  dodge('dodge', 'DODGE'),
  fiat('fiat', 'FIAT'),
  ford('ford', 'FORD'),
  geely('geely', 'GEELY'),
  gmc('gmc', 'GMC'),
  greatWall('greatWall', 'GREAT WALL'),
  haval('haval', 'HAVAL'),
  honda('honda', 'HONDA'),
  hyundai('hyundai', 'HYUNDAI'),
  infiniti('infiniti', 'INFINITI'),
  isuzu('isuzu', 'ISUZU'),
  jaguar('jaguar', 'JAGUAR'),
  jeep('jeep', 'JEEP'),
  jetour('jetour', 'JETOUR'),
  kia('kia', 'KIA'),
  landRover('landRover', 'LAND ROVER'),
  lexus('lexus', 'LEXUS'),
  lincoln('lincoln', 'LINCOLN'),
  mazda('mazda', 'MAZDA'),
  mercedesBenz('mercedesBenz', 'MERCEDES-BENZ'),
  mg('mg', 'MG'),
  mini('mini', 'MINI'),
  mitsubishi('mitsubishi', 'MITSUBISHI'),
  nissan('nissan', 'NISSAN'),
  opel('opel', 'OPEL'),
  peugeot('peugeot', 'PEUGEOT'),
  porsche('porsche', 'PORSCHE'),
  renault('renault', 'RENAULT'),
  seat('seat', 'SEAT'),
  skoda('skoda', 'SKODA'),
  subaru('subaru', 'SUBARU'),
  suzuki('suzuki', 'SUZUKI'),
  tesla('tesla', 'TESLA'),
  toyota('toyota', 'TOYOTA'),
  volkswagen('volkswagen', 'VOLKSWAGEN'),
  volvo('volvo', 'VOLVO'),
  other('other', 'OTHER');

  const CarMake(this.key, this.label);

  final String key;
  final String label;

  static CarMake fromKey(String key) => _fromKey(values, key, (m) => m.key);
}

enum CylinderCount {
  three('3', '3'),
  four('4', '4'),
  five('5', '5'),
  six('6', '6'),
  eight('8', '8'),
  ten('10', '10'),
  twelve('12', '12'),
  electric('electric', 'Electric');

  const CylinderCount(this.key, this.label);

  final String key;
  final String label;

  static CylinderCount fromKey(String key) =>
      _fromKey(values, key, (c) => c.key);
}

enum BodyType {
  sedan('sedan', 'SEDAN'),
  suv('suv', 'SUV'),
  pickup('pickup', 'PICKUP'),
  hatchback('hatchback', 'HATCHBACK'),
  coupe('coupe', 'COUPE'),
  van('van', 'VAN'),
  other('other', 'OTHER');

  const BodyType(this.key, this.label);

  final String key;
  final String label;

  static BodyType fromKey(String key) => _fromKey(values, key, (b) => b.key);
}

enum RegistrationStatus {
  newImport('newImport', 'New import'),
  alreadyRegistered('alreadyRegistered', 'Already registered');

  const RegistrationStatus(this.key, this.label);

  final String key;
  final String label;

  static RegistrationStatus fromKey(String key) =>
      _fromKey(values, key, (s) => s.key);
}

enum PriceRecordSource {
  office('office', 'Office'),
  external('external', 'External');

  const PriceRecordSource(this.key, this.label);

  final String key;
  final String label;

  static PriceRecordSource fromKey(String key) =>
      _fromKey(values, key, (s) => s.key);
}

T _fromKey<T>(List<T> values, String key, String Function(T) keyOf) {
  for (final value in values) {
    if (keyOf(value) == key) return value;
  }
  throw FormatException('Unknown value "$key" for $T');
}
