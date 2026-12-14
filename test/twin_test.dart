import 'package:dijital_ikiz/logic/body_shape.dart';
import 'package:dijital_ikiz/logic/twin.dart';
import 'package:dijital_ikiz/models/measurement.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

final profile = Profile(
  name: 'Test',
  sex: Sex.male,
  birthDate: DateTime(1995, 6, 1),
  heightCm: 180,
  startWeightKg: 95,
  goalWeightKg: 85,
  activity: Activity.light,
  plannedDeficit: 500,
  startedAt: DateTime(2026, 1, 1),
);

void main() {
  test('BMR matches Mifflin–St Jeor', () {
    // 10*95 + 6.25*180 - 5*30 + 5 = 1930
    expect(Twin.bmr(sex: Sex.male, weightKg: 95, heightCm: 180, age: 30), 1930);
  });

  test('500 kcal deficit loses roughly 0.45 kg/week and slows down', () {
    final day = DateTime(2026, 1, 1);
    final intake = Twin.tdee(profile, 95, day) - 500;
    final sim = Twin.simulate(
      profile: profile,
      startWeight: 95,
      startDay: day,
      dailyIntake: intake,
      dailyWorkoutKcal: 0,
      maxDays: 180,
    );
    final firstWeek = 95 - sim[7].weight;
    final lastWeek = sim[173].weight - sim[180].weight;
    expect(firstWeek, closeTo(0.45, 0.02));
    expect(lastWeek, lessThan(firstWeek)); // metabolic slowdown
  });

  test('trend smooths noisy weigh-ins and rate is negative when losing', () {
    final start = DateTime(2026, 1, 1);
    final entries = [
      for (var i = 0; i < 28; i++)
        BodyEntry(
          id: '$i',
          date: start.add(Duration(days: i)),
          weightKg: 95 - i * 0.07 + (i.isEven ? 0.6 : -0.6),
        ),
    ];
    expect(Twin.trend(entries).length, 28);
    final rate = Twin.weeklyRate(entries, start.add(const Duration(days: 27)))!;
    expect(rate, lessThan(0));
  });

  test('calibration detects a faster metabolism than the formula', () {
    final start = DateTime(2026, 1, 1);
    final tdee = Twin.tdee(profile, 95, start);
    // Eats exactly the formula TDEE but still loses 0.5 kg/week.
    final body = [
      for (var i = 0; i <= 28; i++)
        BodyEntry(
          id: 'b$i',
          date: start.add(Duration(days: i)),
          weightKg: 95 - i * 0.5 / 7,
        ),
    ];
    final food = [
      for (var i = 0; i < 28; i++)
        FoodEntry(
          id: 'f$i',
          date: start.add(Duration(days: i)),
          meal: Meal.lunch,
          name: 'x',
          kcal: tdee.round(),
        ),
    ];
    final cal = Twin.calibrate(
      profile: profile,
      body: body,
      food: food,
      workouts: const [],
      now: start.add(const Duration(days: 28)),
    );
    expect(cal, isNotNull);
    expect(cal!.factor, greaterThan(1.05));
  });

  test('U.S. Navy body fat (male, metric)', () {
    // 495 / (1.0324 − 0.19077·log10(50) + 0.15456·log10(180)) − 450 ≈ 18.4
    final v = Twin.navyBodyFat(
      sex: Sex.male,
      heightCm: 180,
      neckCm: 40,
      waistCm: 90,
    )!;
    expect(v, closeTo(18.4, 0.2));
    expect(
      Twin.navyBodyFat(sex: Sex.female, heightCm: 165, neckCm: 32, waistCm: 75),
      isNull,
    ); // women need hip
  });

  test('Katch–McArdle uses lean mass', () {
    expect(
      Twin.katchMcArdle(weightKg: 80, bodyFatPct: 20),
      closeTo(1752.4, 0.01),
    );
  });

  test('body measures: real values win, goal body is slimmer', () {
    final body = [
      Measurement(
        id: '1',
        date: DateTime(2026, 2, 1),
        values: {MeasureField.waist: 101},
      ),
    ];
    final m = BodyMeasures.resolve(profile, 95, body);
    expect(m.waist, 101);
    expect(m.estimated.contains('waist'), isFalse);
    expect(m.estimated.contains('chest'), isTrue);
    final goal = m.atWeight(95, 85);
    expect(goal.waist, lessThan(m.waist));
  });

  test('Keytel heart-rate estimate (net of resting burn)', () {
    // Male, 30 y, 80 kg, HR 150: kJ/min = -55.0969 + 94.635 + 15.904 + 6.051
    // = 61.493 → 14.70 kcal/min gross; resting BMR 1780/1440 = 1.24 kcal/min.
    final v = Twin.heartRateKcal(
      sex: Sex.male,
      age: 30,
      weightKg: 80,
      heightCm: 180,
      avgHr: 150,
      minutes: 30,
    )!;
    expect(v, closeTo((61.493 / 4.184 - 1780 / 1440) * 30, 2));
    expect(
      Twin.heartRateKcal(
        sex: Sex.male,
        age: 30,
        weightKg: 80,
        heightCm: 180,
        avgHr: 70,
        minutes: 30,
      ),
      isNull,
    );
  });

  test('lift log: top weight, Epley 1RM, volume', () {
    final l = LiftLog(
      id: '1',
      date: DateTime(2026),
      exerciseId: 'lat_pulldown',
      sets: const [LiftSet(50, 12), LiftSet(55, 10), LiftSet(60, 6)],
    );
    expect(l.topWeight, 60);
    expect(l.bestOneRepMax, closeTo(55 * (1 + 10 / 30), 0.01)); // 73.3
    expect(l.volume, 50 * 12 + 55 * 10 + 60 * 6);
  });

  test('workout kcal uses net MET', () {
    // (9.8-1) * 80 kg * 0.5 h = 352 (moderate run)
    expect(Twin.workoutKcal(WorkoutType.run, 30, 80), 352);
    // vigorous: (11.5-1) * 80 * 0.5 = 420
    expect(
      Twin.workoutKcal(WorkoutType.run, 30, 80, intensity: Intensity.vigorous),
      420,
    );
  });

  test('gain goal: surplus target, direction-aware goal date', () {
    final g = Profile(
      name: 'G',
      sex: Sex.male,
      birthDate: DateTime(2000),
      heightCm: 178,
      startWeightKg: 60,
      goalWeightKg: 66,
      activity: Activity.moderate,
      plannedDeficit: 300,
      startedAt: DateTime(2026, 1, 1),
      goal: GoalKind.gain,
    );
    expect(g.intakeOffset, 300);
    expect(g.reached(65.9), isFalse);
    expect(g.reached(66), isTrue);
    expect(g.progressKg(62), 2);
    final tdee = Twin.tdee(g, 60, DateTime(2026, 1, 1));
    final sim = Twin.simulate(
      profile: g,
      startWeight: 60,
      startDay: DateTime(2026, 1, 1),
      dailyIntake: tdee + 300,
      dailyWorkoutKcal: 0,
      maxDays: 730,
      stopAtGoal: true,
    );
    expect(sim.last.weight, greaterThan(60));
    expect(Twin.goalDate(sim, g), isNotNull);
    expect(Profile.fromJson(g.toJson()).goal, GoalKind.gain);
    final old = g.toJson()..remove('goal');
    expect(Profile.fromJson(old).goal, GoalKind.lose);
  });
}
