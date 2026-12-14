/// Data records kept by the digital twin.
library;

enum Sex { male, female }

/// Daily activity outside of logged workouts (used for the TDEE multiplier).
enum Activity {
  sedentary('Masa başı', 'Gün boyu çoğunlukla oturuyorum', 1.2),
  light('Hafif hareketli', 'Biraz yürüyorum, ayaktayım', 1.375),
  moderate('Hareketli', 'İşim fiziksel ya da çok yürüyorum', 1.55),
  heavy('Çok hareketli', 'Ağır fiziksel iş yapıyorum', 1.725);

  final String label;
  final String hint;
  final double factor;
  const Activity(this.label, this.hint, this.factor);
}

/// Which way the user wants their weight to go.
enum GoalKind {
  lose('Kilo vermek'),
  gain('Kilo almak');

  final String label;
  const GoalKind(this.label);
}

class Profile {
  final String name;
  final Sex sex;
  final DateTime birthDate;
  final double heightCm;
  final double startWeightKg;
  final double goalWeightKg;
  final Activity activity;

  /// Planned daily calorie gap (kcal): a deficit when losing, a surplus
  /// when gaining. Always positive; [goal] gives the direction.
  final int plannedDeficit;
  final DateTime startedAt;
  final GoalKind goal;

  const Profile({
    required this.name,
    required this.sex,
    required this.birthDate,
    required this.heightCm,
    required this.startWeightKg,
    required this.goalWeightKg,
    required this.activity,
    required this.plannedDeficit,
    required this.startedAt,
    this.goal = GoalKind.lose,
  });

  bool get gaining => goal == GoalKind.gain;

  /// Intake target relative to expenditure: −deficit or +surplus.
  int get intakeOffset => gaining ? plannedDeficit : -plannedDeficit;

  /// Whether [weightKg] is at or past the goal in the chosen direction.
  bool reached(double weightKg) =>
      gaining ? weightKg >= goalWeightKg : weightKg <= goalWeightKg;

  /// Signed so that a positive value is progress toward the goal.
  double progressKg(double weightKg) =>
      gaining ? weightKg - startWeightKg : startWeightKg - weightKg;

  int ageOn(DateTime day) {
    var age = day.year - birthDate.year;
    if (day.month < birthDate.month ||
        (day.month == birthDate.month && day.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  Profile copyWith({
    String? name,
    Sex? sex,
    DateTime? birthDate,
    double? heightCm,
    double? startWeightKg,
    double? goalWeightKg,
    Activity? activity,
    int? plannedDeficit,
    GoalKind? goal,
  }) => Profile(
    name: name ?? this.name,
    sex: sex ?? this.sex,
    birthDate: birthDate ?? this.birthDate,
    heightCm: heightCm ?? this.heightCm,
    startWeightKg: startWeightKg ?? this.startWeightKg,
    goalWeightKg: goalWeightKg ?? this.goalWeightKg,
    activity: activity ?? this.activity,
    plannedDeficit: plannedDeficit ?? this.plannedDeficit,
    startedAt: startedAt,
    goal: goal ?? this.goal,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'sex': sex.name,
    'birthDate': birthDate.toIso8601String(),
    'heightCm': heightCm,
    'startWeightKg': startWeightKg,
    'goalWeightKg': goalWeightKg,
    'activity': activity.name,
    'plannedDeficit': plannedDeficit,
    'startedAt': startedAt.toIso8601String(),
    'goal': goal.name,
  };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    name: j['name'] as String,
    sex: Sex.values.byName(j['sex'] as String),
    birthDate: DateTime.parse(j['birthDate'] as String),
    heightCm: (j['heightCm'] as num).toDouble(),
    startWeightKg: (j['startWeightKg'] as num).toDouble(),
    goalWeightKg: (j['goalWeightKg'] as num).toDouble(),
    activity: Activity.values.byName(j['activity'] as String),
    plannedDeficit: j['plannedDeficit'] as int,
    startedAt: DateTime.parse(j['startedAt'] as String),
    goal: GoalKind.values.firstWhere(
      (g) => g.name == j['goal'],
      orElse: () => GoalKind.lose,
    ),
  );
}

/// One weigh-in, optionally with body measurements.
class BodyEntry {
  final String id;
  final DateTime date;
  final double weightKg;
  final double? waistCm;
  final double? hipCm;
  final double? bodyFatPct;
  final double? neckCm;
  final double? chestCm;
  final double? thighCm;
  final double? armCm;

  const BodyEntry({
    required this.id,
    required this.date,
    required this.weightKg,
    this.waistCm,
    this.hipCm,
    this.bodyFatPct,
    this.neckCm,
    this.chestCm,
    this.thighCm,
    this.armCm,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'weightKg': weightKg,
    'waistCm': waistCm,
    'hipCm': hipCm,
    'bodyFatPct': bodyFatPct,
    'neckCm': neckCm,
    'chestCm': chestCm,
    'thighCm': thighCm,
    'armCm': armCm,
  };

  factory BodyEntry.fromJson(Map<String, dynamic> j) {
    double? n(String k) => (j[k] as num?)?.toDouble();
    return BodyEntry(
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      weightKg: (j['weightKg'] as num).toDouble(),
      waistCm: n('waistCm'),
      hipCm: n('hipCm'),
      bodyFatPct: n('bodyFatPct'),
      neckCm: n('neckCm'),
      chestCm: n('chestCm'),
      thighCm: n('thighCm'),
      armCm: n('armCm'),
    );
  }
}

/// How hard a session felt, judged with the "talk test".
enum Intensity {
  light('Hafif', 'Rahatça konuşabiliyorum'),
  moderate('Orta', 'Konuşabiliyorum ama şarkı söyleyemem'),
  vigorous('Yoğun', 'Birkaç kelimeden fazla konuşamıyorum');

  final String label;
  final String hint;
  const Intensity(this.label, this.hint);
}

/// Workout types with MET values for light / moderate / vigorous effort,
/// taken from the closest entries of the 2011 Compendium of Physical
/// Activities (Ainsworth et al.).
enum WorkoutType {
  walk('Yürüyüş', [2.8, 3.5, 5.0]),
  run('Koşu', [7.0, 9.8, 11.5]),
  cycle('Bisiklet', [4.0, 6.8, 10.0]),
  swim('Yüzme', [5.8, 8.3, 9.8]),
  weights('Ağırlık', [3.5, 5.0, 6.0]),
  hiit('HIIT / Devre', [5.0, 8.0, 10.0]),
  elliptical('Eliptik', [4.0, 5.0, 6.5]),
  rowing('Kürek makinesi', [4.8, 7.0, 8.5]),
  stairs('Merdiven / Stepper', [4.0, 6.0, 9.0]),
  jumpRope('İp atlama', [8.8, 11.8, 12.3]),
  football('Futbol', [5.0, 7.0, 10.0]),
  basketball('Basketbol', [4.5, 6.5, 8.0]),
  tennis('Tenis', [5.0, 7.3, 8.0]),
  boxing('Boks / Kickboks', [5.5, 7.8, 10.0]),
  dance('Dans / Zumba', [5.0, 6.5, 7.3]),
  yoga('Yoga / Pilates', [2.5, 3.0, 4.0]),
  other('Diğer', [3.5, 5.0, 7.0]);

  final String label;
  final List<double> mets;
  const WorkoutType(this.label, this.mets);

  double met(Intensity i) => mets[i.index];
}

class Workout {
  final String id;
  final DateTime date;
  final WorkoutType type;
  final int minutes;
  final Intensity intensity;

  /// Average heart rate during the session, if the user knows it.
  final int? avgHr;

  /// Burned calories (net, on top of everyday expenditure).
  final int kcal;
  final String note;

  const Workout({
    required this.id,
    required this.date,
    required this.type,
    required this.minutes,
    required this.kcal,
    this.intensity = Intensity.moderate,
    this.avgHr,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'type': type.name,
    'minutes': minutes,
    'kcal': kcal,
    'intensity': intensity.name,
    'avgHr': avgHr,
    'note': note,
  };

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    type: WorkoutType.values.byName(j['type'] as String),
    minutes: j['minutes'] as int,
    kcal: j['kcal'] as int,
    intensity: Intensity.values.byName(
      (j['intensity'] as String?) ?? Intensity.moderate.name,
    ),
    avgHr: j['avgHr'] as int?,
    note: (j['note'] as String?) ?? '',
  );
}

/// One set of a strength exercise.
class LiftSet {
  final double weightKg;
  final int reps;
  const LiftSet(this.weightKg, this.reps);

  /// Estimated one-rep max (Epley).
  double get oneRepMax => reps <= 1 ? weightKg : weightKg * (1 + reps / 30);

  Map<String, dynamic> toJson() => {'w': weightKg, 'r': reps};
  factory LiftSet.fromJson(Map<String, dynamic> j) =>
      LiftSet((j['w'] as num).toDouble(), j['r'] as int);
}

/// All sets of one exercise done on one day.
class LiftLog {
  final String id;
  final DateTime date;
  final String exerciseId;
  final List<LiftSet> sets;
  final String note;

  const LiftLog({
    required this.id,
    required this.date,
    required this.exerciseId,
    required this.sets,
    this.note = '',
  });

  double get topWeight => sets.isEmpty
      ? 0
      : sets.map((s) => s.weightKg).reduce((a, b) => a > b ? a : b);

  double get bestOneRepMax => sets.isEmpty
      ? 0
      : sets.map((s) => s.oneRepMax).reduce((a, b) => a > b ? a : b);

  /// Total weight moved (kg × reps).
  double get volume => sets.fold(0.0, (s, x) => s + x.weightKg * x.reps);

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'ex': exerciseId,
    'sets': sets.map((s) => s.toJson()).toList(),
    'note': note,
  };

  factory LiftLog.fromJson(Map<String, dynamic> j) => LiftLog(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    exerciseId: j['ex'] as String,
    sets: [
      for (final s in (j['sets'] as List))
        LiftSet.fromJson((s as Map).cast<String, dynamic>()),
    ],
    note: (j['note'] as String?) ?? '',
  );
}

enum Meal {
  breakfast('Kahvaltı'),
  lunch('Öğle'),
  dinner('Akşam'),
  snack('Ara öğün');

  final String label;
  const Meal(this.label);
}

class FoodEntry {
  final String id;
  final DateTime date;
  final Meal meal;
  final String name;
  final int kcal;

  const FoodEntry({
    required this.id,
    required this.date,
    required this.meal,
    required this.name,
    required this.kcal,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'meal': meal.name,
    'name': name,
    'kcal': kcal,
  };

  factory FoodEntry.fromJson(Map<String, dynamic> j) => FoodEntry(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    meal: Meal.values.byName(j['meal'] as String),
    name: j['name'] as String,
    kcal: j['kcal'] as int,
  );
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
