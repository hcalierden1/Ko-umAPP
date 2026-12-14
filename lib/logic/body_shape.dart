import '../models/measurement.dart';
import '../models/models.dart';

/// Body circumferences (cm). Values the user did
/// not measure are estimated from height, weight and sex.
class BodyMeasures {
  final double heightCm;
  final double neck, chest, waist, hip, thigh, arm;

  /// Names of measures that were estimated rather than measured.
  final Set<String> estimated;
  final Sex sex;

  const BodyMeasures({
    required this.sex,
    required this.heightCm,
    required this.neck,
    required this.chest,
    required this.waist,
    required this.hip,
    required this.thigh,
    required this.arm,
    this.estimated = const {},
  });

  /// Rough population estimates from BMI (linear fits, ±10%). Only used to
  /// fill in gaps; real tape measurements always win.
  static BodyMeasures estimate(Sex sex, double heightCm, double weightKg) {
    final m = heightCm / 100;
    final bmi = weightKg / (m * m);
    final male = sex == Sex.male;
    return BodyMeasures(
      sex: sex,
      heightCm: heightCm,
      neck: male ? 0.6 * bmi + 23 : 0.5 * bmi + 20,
      chest: male ? 2.2 * bmi + 45 : 2.0 * bmi + 42,
      waist: male ? 2.9 * bmi + 13 : 2.6 * bmi + 13,
      hip: male ? 1.8 * bmi + 55 : 2.2 * bmi + 50,
      thigh: male ? 1.2 * bmi + 26 : 1.4 * bmi + 24,
      arm: male ? 0.9 * bmi + 10 : 0.9 * bmi + 7,
      estimated: const {'neck', 'chest', 'waist', 'hip', 'thigh', 'arm'},
    );
  }

  /// Latest measured value of each field (searching back through history),
  /// estimates for the rest.
  static BodyMeasures resolve(
    Profile p,
    double weightKg,
    List<Measurement> newestFirst,
  ) {
    final est = estimate(p.sex, p.heightCm, weightKg);
    final missing = <String>{};
    double pick(String key, MeasureField f, double fallback) {
      for (final e in newestFirst) {
        final v = e[f];
        if (v != null) return v;
      }
      missing.add(key);
      return fallback;
    }

    // Right and left averaged; one side alone is used as is.
    double pickPair(String key, MeasureField r, MeasureField l, double fb) {
      for (final e in newestFirst) {
        final a = e[r], b = e[l];
        if (a != null && b != null) return (a + b) / 2;
        if (a != null || b != null) return a ?? b!;
      }
      missing.add(key);
      return fb;
    }

    return BodyMeasures(
      sex: p.sex,
      heightCm: p.heightCm,
      neck: pick('neck', MeasureField.neck, est.neck),
      chest: pick('chest', MeasureField.chest, est.chest),
      waist: pick('waist', MeasureField.waist, est.waist),
      hip: pick('hip', MeasureField.hip, est.hip),
      thigh: pickPair(
        'thigh',
        MeasureField.thighRight,
        MeasureField.thighLeft,
        est.thigh,
      ),
      arm: pickPair(
        'arm',
        MeasureField.armRight,
        MeasureField.armLeft,
        est.arm,
      ),
      estimated: missing,
    );
  }

  /// The same body at another weight: every circumference is scaled by how
  /// much the population estimate changes between the two weights.
  BodyMeasures atWeight(double fromKg, double toKg) {
    final a = estimate(sex, heightCm, fromKg);
    final b = estimate(sex, heightCm, toKg);
    double s(double v, double ea, double eb) => v * eb / ea;
    return BodyMeasures(
      sex: sex,
      heightCm: heightCm,
      neck: s(neck, a.neck, b.neck),
      chest: s(chest, a.chest, b.chest),
      waist: s(waist, a.waist, b.waist),
      hip: s(hip, a.hip, b.hip),
      thigh: s(thigh, a.thigh, b.thigh),
      arm: s(arm, a.arm, b.arm),
      estimated: estimated,
    );
  }
}
