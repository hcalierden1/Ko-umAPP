import 'dart:math' as math;

import '../models/models.dart';

/// Energy stored in one kilogram of body fat (approximation used widely).
const kcalPerKg = 7700.0;

/// The "digital twin": a small energy-balance model of the body that is
/// calibrated with the user's own logs and can be run forward in time.
class Twin {
  /// Mifflin–St Jeor basal metabolic rate.
  static double bmr({
    required Sex sex,
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
    return sex == Sex.male ? base + 5 : base - 161;
  }

  /// Katch–McArdle BMR from lean body mass (needs a body-fat estimate).
  static double katchMcArdle({
    required double weightKg,
    required double bodyFatPct,
  }) => 370 + 21.6 * weightKg * (1 - bodyFatPct / 100);

  /// U.S. Navy circumference method (Hodgdon & Beckett 1984), metric form.
  /// Men: waist at the navel. Women: waist at the narrowest point and hip at
  /// the widest point. Returns null for impossible inputs.
  static double? navyBodyFat({
    required Sex sex,
    required double heightCm,
    required double neckCm,
    required double waistCm,
    double? hipCm,
  }) {
    double log10(double x) => math.log(x) / math.ln10;
    double v;
    if (sex == Sex.male) {
      if (waistCm - neckCm <= 0) return null;
      v =
          495 /
              (1.0324 -
                  0.19077 * log10(waistCm - neckCm) +
                  0.15456 * log10(heightCm)) -
          450;
    } else {
      if (hipCm == null || waistCm + hipCm - neckCm <= 0) return null;
      v =
          495 /
              (1.29579 -
                  0.35004 * log10(waistCm + hipCm - neckCm) +
                  0.22100 * log10(heightCm)) -
          450;
    }
    if (v.isNaN || v < 2 || v > 70) return null;
    return v;
  }

  /// Everyday expenditure without logged workouts.
  static double tdee(Profile p, double weightKg, DateTime on) =>
      bmr(
        sex: p.sex,
        weightKg: weightKg,
        heightCm: p.heightCm,
        age: p.ageOn(on),
      ) *
      p.activity.factor;

  /// Calories burned by a workout on top of the everyday expenditure
  /// (net MET, since resting burn is already counted in TDEE).
  static int workoutKcal(
    WorkoutType type,
    int minutes,
    double weightKg, {
    Intensity intensity = Intensity.moderate,
  }) => ((type.met(intensity) - 1) * weightKg * minutes / 60).round();

  /// Heart-rate based estimate (Keytel et al. 2005, J Sports Sci 23:289–297),
  /// valid roughly for average HR 90–180 bpm during steady exercise.
  /// Returns net kcal: the resting burn for the same minutes is subtracted,
  /// because it is already counted in the daily expenditure.
  static int? heartRateKcal({
    required Sex sex,
    required int age,
    required double weightKg,
    required double heightCm,
    required int avgHr,
    required int minutes,
  }) {
    if (avgHr < 90 || avgHr > 200 || minutes <= 0) return null;
    final kjPerMin = sex == Sex.male
        ? -55.0969 + 0.6309 * avgHr + 0.1988 * weightKg + 0.2017 * age
        : -20.4022 + 0.4472 * avgHr - 0.1263 * weightKg + 0.074 * age;
    final gross = kjPerMin / 4.184 * minutes;
    final resting =
        bmr(sex: sex, weightKg: weightKg, heightCm: heightCm, age: age) /
        1440 *
        minutes;
    final net = gross - resting;
    return net <= 0 ? 0 : net.round();
  }

  static double bmi(double weightKg, double heightCm) {
    final m = heightCm / 100;
    return weightKg / (m * m);
  }

  static String bmiLabel(double bmi) {
    if (bmi < 18.5) return 'Zayıf';
    if (bmi < 25) return 'Normal';
    if (bmi < 30) return 'Fazla kilolu';
    if (bmi < 35) return 'Obez (1. derece)';
    return 'Obez (2+ derece)';
  }

  /// Safe minimum daily intake without medical supervision
  /// (NHLBI 1998: 1000–1200 kcal women, 1200–1600 kcal men for weight loss;
  /// the higher end is used as a floor).
  static int minIntake(Sex sex) => sex == Sex.male ? 1500 : 1200;

  /// Smoothed "trend" weight per weigh-in day. Daily scale numbers jump
  /// around with water and food, so the trend is what the twin trusts.
  static List<({DateTime day, double weight, double trend})> trend(
    List<BodyEntry> entries,
  ) {
    if (entries.isEmpty) return const [];
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    const alpha = 0.1;
    final out = <({DateTime day, double weight, double trend})>[];
    double? t;
    DateTime? last;
    for (final e in sorted) {
      final d = dayOf(e.date);
      if (t == null) {
        t = e.weightKg;
      } else {
        final gap = math.max(1, d.difference(last!).inDays);
        final a = 1 - math.pow(1 - alpha, gap).toDouble();
        t = t + a * (e.weightKg - t);
      }
      last = d;
      if (out.isNotEmpty && sameDay(out.last.day, d)) out.removeLast();
      out.add((day: d, weight: e.weightKg, trend: t));
    }
    return out;
  }

  /// Least-squares slope of the trend over the last [days] days, in kg/week.
  /// Null when there is not enough data.
  static double? weeklyRate(
    List<BodyEntry> entries,
    DateTime now, {
    int days = 28,
  }) {
    final from = dayOf(now).subtract(Duration(days: days));
    final pts = trend(entries).where((p) => !p.day.isBefore(from)).toList();
    if (pts.length < 3) return null;
    final span = pts.last.day.difference(pts.first.day).inDays;
    if (span < 7) return null;
    final xs = pts.map(
      (p) => p.day.difference(pts.first.day).inDays.toDouble(),
    );
    final ys = pts.map((p) => p.trend);
    final n = pts.length;
    final mx = xs.reduce((a, b) => a + b) / n;
    final my = ys.reduce((a, b) => a + b) / n;
    var num = 0.0, den = 0.0;
    for (var i = 0; i < n; i++) {
      final dx = xs.elementAt(i) - mx;
      num += dx * (ys.elementAt(i) - my);
      den += dx * dx;
    }
    if (den == 0) return null;
    return num / den * 7;
  }

  /// Compares what the formulas predict with what really happened on the
  /// scale. Returns a factor (0.8–1.2) the twin multiplies its expenditure
  /// with, or null if the logs are too sparse to judge.
  static Calibration? calibrate({
    required Profile profile,
    required List<BodyEntry> body,
    required List<FoodEntry> food,
    required List<Workout> workouts,
    required DateTime now,
    int days = 28,
  }) {
    final today = dayOf(now);
    final from = today.subtract(Duration(days: days));
    final pts = trend(body).where((p) => !p.day.isBefore(from)).toList();
    if (pts.length < 3) return null;
    final start = pts.first, end = pts.last;
    final span = end.day.difference(start.day).inDays;
    if (span < 14) return null;

    // Only days with food logged count; require most days to be logged.
    final intakeByDay = <DateTime, int>{};
    for (final f in food) {
      final d = dayOf(f.date);
      if (d.isBefore(start.day) || !d.isBefore(end.day)) continue;
      intakeByDay[d] = (intakeByDay[d] ?? 0) + f.kcal;
    }
    if (intakeByDay.length < span * 0.7) return null;
    final avgIntake =
        intakeByDay.values.reduce((a, b) => a + b) / intakeByDay.length;

    var burned = 0;
    for (final w in workouts) {
      final d = dayOf(w.date);
      if (!d.isBefore(start.day) && d.isBefore(end.day)) burned += w.kcal;
    }
    final avgWorkout = burned / span;

    final lost = start.trend - end.trend;
    final observed = avgIntake + lost * kcalPerKg / span;
    final midWeight = (start.trend + end.trend) / 2;
    final modeled = tdee(profile, midWeight, now) + avgWorkout;
    final factor = (observed / modeled).clamp(0.8, 1.2);
    return Calibration(
      factor: factor,
      observedTdee: observed.round(),
      modeledTdee: modeled.round(),
      days: span,
    );
  }

  /// Runs the twin forward day by day. Expenditure is recomputed every day
  /// because a lighter body burns less — that is why progress slows down.
  static List<SimPoint> simulate({
    required Profile profile,
    required double startWeight,
    required DateTime startDay,
    required double dailyIntake,
    required double dailyWorkoutKcal,
    double calibration = 1.0,
    int maxDays = 365,
    bool stopAtGoal = false,
  }) {
    final out = <SimPoint>[SimPoint(startDay, startWeight)];
    var w = startWeight;
    for (var i = 1; i <= maxDays; i++) {
      final day = startDay.add(Duration(days: i));
      final burn = tdee(profile, w, day) * calibration + dailyWorkoutKcal;
      w -= (burn - dailyIntake) / kcalPerKg;
      out.add(SimPoint(day, w));
      if (stopAtGoal && profile.reached(w)) break;
    }
    return out;
  }

  /// First simulated day the goal is reached, if within the horizon.
  static DateTime? goalDate(List<SimPoint> sim, Profile profile) {
    for (final p in sim) {
      if (profile.reached(p.weight)) return p.day;
    }
    return null;
  }
}

class SimPoint {
  final DateTime day;
  final double weight;
  const SimPoint(this.day, this.weight);
}

class Calibration {
  final double factor;
  final int observedTdee;
  final int modeledTdee;
  final int days;
  const Calibration({
    required this.factor,
    required this.observedTdee,
    required this.modeledTdee,
    required this.days,
  });
}
