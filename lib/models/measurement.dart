/// A body measurement the user can track over time.
enum MeasureField {
  neck(
    'Boyun',
    'cm',
    20,
    70,
    'Âdem elmasının hemen altından, yere paralel.',
    true,
  ),
  shoulder(
    'Omuz',
    'cm',
    70,
    180,
    'Omuzların en geniş yerinden, kollar yanda.',
    false,
  ),
  chest(
    'Göğüs',
    'cm',
    60,
    200,
    'Meme ucu hizasından, nefesini verirken.',
    false,
  ),
  waist(
    'Bel',
    'cm',
    40,
    200,
    'Göbek deliği hizasından, karnını içine çekmeden.',
    true,
  ),
  hip(
    'Kalça',
    'cm',
    50,
    200,
    'Kalçanın en geniş yerinden, ayaklar bitişik.',
    true,
  ),
  thighRight(
    'Sağ uyluk',
    'cm',
    30,
    110,
    'Bacağın en kalın yerinden (kasığın hemen altı).',
    true,
  ),
  thighLeft(
    'Sol uyluk',
    'cm',
    30,
    110,
    'Bacağın en kalın yerinden (kasığın hemen altı).',
    true,
  ),
  calfRight(
    'Sağ baldır',
    'cm',
    20,
    70,
    'Baldırın en kalın yerinden, ayakta.',
    false,
  ),
  calfLeft(
    'Sol baldır',
    'cm',
    20,
    70,
    'Baldırın en kalın yerinden, ayakta.',
    false,
  ),
  armRight(
    'Sağ kol',
    'cm',
    15,
    70,
    'Pazunun en kalın yerinden, kol gevşekken.',
    false,
  ),
  armLeft(
    'Sol kol',
    'cm',
    15,
    70,
    'Pazunun en kalın yerinden, kol gevşekken.',
    false,
  ),
  bodyFat(
    'Yağ oranı',
    '%',
    3,
    70,
    'Tartı ya da kaliperle ölçtüysen gir.',
    true,
  );

  final String label, unit, hint;
  final double min, max;

  /// For someone losing weight, a smaller value is progress.
  final bool lowerIsBetter;

  /// The left-side twin of a right-side field (shown side by side).
  MeasureField? get leftPair => switch (this) {
    thighRight => thighLeft,
    calfRight => calfLeft,
    armRight => armLeft,
    _ => null,
  };

  bool get isLeft => this == thighLeft || this == calfLeft || this == armLeft;

  /// Name of the limb without the side, e.g. 'Kol'.
  String get limb => switch (this) {
    thighRight || thighLeft => 'Uyluk',
    calfRight || calfLeft => 'Baldır',
    armRight || armLeft => 'Kol',
    _ => label,
  };

  const MeasureField(
    this.label,
    this.unit,
    this.min,
    this.max,
    this.hint,
    this.lowerIsBetter,
  );
}

/// One measuring session: any subset of the fields, on one date.
class Measurement {
  final String id;
  final DateTime date;
  final Map<MeasureField, double> values;

  const Measurement({
    required this.id,
    required this.date,
    required this.values,
  });

  double? operator [](MeasureField f) => values[f];

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'values': {for (final e in values.entries) e.key.name: e.value},
  };

  factory Measurement.fromJson(Map<String, dynamic> j) {
    final raw = (j['values'] as Map?) ?? const {};
    final values = <MeasureField, double>{};
    for (final f in MeasureField.values) {
      final v = raw[f.name];
      if (v is num) values[f] = v.toDouble();
    }
    // Older versions kept one value per limb; it applies to both sides.
    for (final (old, r, l) in const [
      ('thigh', MeasureField.thighRight, MeasureField.thighLeft),
      ('calf', MeasureField.calfRight, MeasureField.calfLeft),
      ('arm', MeasureField.armRight, MeasureField.armLeft),
    ]) {
      final v = raw[old];
      if (v is num && values[r] == null && values[l] == null) {
        values[r] = values[l] = v.toDouble();
      }
    }
    return Measurement(
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      values: values,
    );
  }
}
