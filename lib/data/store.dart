import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/body_shape.dart';
import 'exercises.dart';
import '../logic/twin.dart';
import '../models/measurement.dart';
import '../models/photo.dart';
import '../services/photo_files.dart';
import '../models/models.dart';

/// Holds everything the twin knows about the user and persists it locally.
class TwinStore extends ChangeNotifier {
  static const _profileKey = 'profile_v1';
  static const _bodyKey = 'body_v1';
  static const _workoutKey = 'workouts_v1';
  static const _foodKey = 'food_v1';
  static const _liftKey = 'lifts_v1';
  static const _customExKey = 'custom_ex_v1';
  static const _measureKey = 'measures_v1';
  static const _photoKey = 'progress_photos_v1';
  static const _tourKey = 'tour_done_v1';
  static const _planKey = 'week_plan_v1';

  /// Prefs of the removed hologram / 3D scan features; deleted on load.
  static const _legacyKeys = [
    'photos_v1',
    'tex_render_pending',
    'scan3d_job_v1',
    'scan3d_model_v1',
    'kiri_url',
    'kiri_key',
    'holo_variant',
  ];

  TwinStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime get now => _clock();

  Profile? _profile;
  final List<BodyEntry> _body = [];
  final List<Workout> _workouts = [];
  final List<FoodEntry> _food = [];
  final List<LiftLog> _lifts = [];
  final List<Exercise> _customEx = [];
  final List<Measurement> _measures = [];
  final List<ProgressPhoto> _photos = [];
  bool _tourDone = false;
  final Map<int, List<String>> _plan = {};

  /// The fixed weekly program: exercise ids for a weekday
  /// (DateTime.monday = 1 … DateTime.sunday = 7). The same every week.
  List<String> planFor(int weekday) => List.unmodifiable(_plan[weekday] ?? []);

  Future<void> addToPlan(int weekday, String exerciseId) {
    final day = _plan.putIfAbsent(weekday, () => []);
    if (!day.contains(exerciseId)) day.add(exerciseId);
    return _savePlan();
  }

  Future<void> removeFromPlan(int weekday, String exerciseId) {
    _plan[weekday]?.remove(exerciseId);
    return _savePlan();
  }

  Future<void> _savePlan() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _planKey,
      jsonEncode({for (final e in _plan.entries) '${e.key}': e.value}),
    );
  }

  /// Whether the first-run guide was finished or skipped.
  bool get tourDone => _tourDone;

  Future<void> finishTour() async {
    _tourDone = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tourKey, true);
  }

  Profile? get profile => _profile;
  List<BodyEntry> get body => List.unmodifiable(_body);
  List<Workout> get workouts => List.unmodifiable(_workouts);
  List<FoodEntry> get food => List.unmodifiable(_food);
  List<LiftLog> get lifts => List.unmodifiable(_lifts);
  List<Exercise> get exercises => [...exerciseLibrary, ..._customEx];

  /// Body measurement sessions, newest first.
  List<Measurement> get measurements => List.unmodifiable(_measures);

  /// Progress photos, newest first.
  List<ProgressPhoto> get photos => List.unmodifiable(_photos);

  Exercise? exercise(String id) {
    for (final e in exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in _legacyKeys) {
      if (prefs.containsKey(k)) await prefs.remove(k);
    }
    final p = prefs.getString(_profileKey);
    if (p != null) {
      _profile = Profile.fromJson(jsonDecode(p) as Map<String, dynamic>);
    }
    _readList(prefs, _bodyKey, _body, BodyEntry.fromJson);
    _readList(prefs, _workoutKey, _workouts, Workout.fromJson);
    _readList(prefs, _foodKey, _food, FoodEntry.fromJson);
    _readList(prefs, _liftKey, _lifts, LiftLog.fromJson);
    _readList(prefs, _customExKey, _customEx, Exercise.fromJson);
    if (prefs.containsKey(_measureKey)) {
      _readList(prefs, _measureKey, _measures, Measurement.fromJson);
    } else {
      // Older versions kept circumferences inside weigh-ins.
      _measures
        ..clear()
        ..addAll(measurementsFromWeighIns(_body));
      if (_measures.isNotEmpty) {
        await prefs.setString(
          _measureKey,
          jsonEncode(_measures.map((e) => e.toJson()).toList()),
        );
      }
    }
    _readList(prefs, _photoKey, _photos, ProgressPhoto.fromJson);
    _tourDone = prefs.getBool(_tourKey) ?? false;
    _plan.clear();
    final plan = prefs.getString(_planKey);
    if (plan != null) {
      try {
        (jsonDecode(plan) as Map<String, dynamic>).forEach((k, v) {
          final d = int.tryParse(k);
          if (d != null && d >= 1 && d <= 7) {
            _plan[d] = [for (final id in v as List) '$id'];
          }
        });
      } catch (_) {
        // Corrupt plan: start with an empty program.
      }
    }
    if (_photos.isNotEmpty) {
      try {
        await PhotoFiles.init();
        // Drop entries whose image is gone (e.g. app data partly cleared).
        _photos.removeWhere((p) => !PhotoFiles.exists(p.file));
      } catch (_) {
        // Storage unavailable: keep the list, images just won't show.
      }
    }
    _sort();
    notifyListeners();
  }

  void _readList<T>(
    SharedPreferences prefs,
    String key,
    List<T> into,
    T Function(Map<String, dynamic>) parse,
  ) {
    into.clear();
    final raw = prefs.getString(key);
    if (raw == null) return;
    into.addAll(
      (jsonDecode(raw) as List).map((e) => parse(e as Map<String, dynamic>)),
    );
  }

  void _sort() {
    _body.sort((a, b) => b.date.compareTo(a.date));
    _workouts.sort((a, b) => b.date.compareTo(a.date));
    _food.sort((a, b) => b.date.compareTo(a.date));
    _lifts.sort((a, b) => b.date.compareTo(a.date));
    _measures.sort((a, b) => b.date.compareTo(a.date));
    _photos.sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> _save() async {
    _sort();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (_profile != null) {
      await prefs.setString(_profileKey, jsonEncode(_profile!.toJson()));
    }
    await prefs.setString(
      _bodyKey,
      jsonEncode(_body.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _workoutKey,
      jsonEncode(_workouts.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _liftKey,
      jsonEncode(_lifts.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _customExKey,
      jsonEncode(_customEx.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _measureKey,
      jsonEncode(_measures.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _photoKey,
      jsonEncode(_photos.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _foodKey,
      jsonEncode(_food.map((e) => e.toJson()).toList()),
    );
  }

  String newId() =>
      '${now.microsecondsSinceEpoch}${math.Random().nextInt(1 << 20)}';

  // ---- Mutations -------------------------------------------------------

  Future<void> setProfile(Profile p, {bool addFirstWeighIn = false}) {
    _profile = p;
    if (addFirstWeighIn && _body.isEmpty) {
      _body.add(BodyEntry(id: newId(), date: now, weightKg: p.startWeightKg));
    }
    return _save();
  }

  Future<void> upsertBody(BodyEntry e) {
    _body.removeWhere((x) => x.id == e.id);
    _body.add(e);
    return _save();
  }

  Future<void> deleteBody(String id) {
    _body.removeWhere((x) => x.id == id);
    return _save();
  }

  Future<void> upsertWorkout(Workout w) {
    _workouts.removeWhere((x) => x.id == w.id);
    _workouts.add(w);
    return _save();
  }

  Future<void> deleteWorkout(String id) {
    _workouts.removeWhere((x) => x.id == id);
    return _save();
  }

  Future<void> upsertFood(FoodEntry f) {
    _food.removeWhere((x) => x.id == f.id);
    _food.add(f);
    return _save();
  }

  Future<void> deleteFood(String id) {
    _food.removeWhere((x) => x.id == id);
    return _save();
  }

  Future<void> upsertLift(LiftLog l) {
    _lifts.removeWhere((x) => x.id == l.id);
    _lifts.add(l);
    return _save();
  }

  Future<void> deleteLift(String id) {
    _lifts.removeWhere((x) => x.id == id);
    return _save();
  }

  Future<Exercise> addCustomExercise(
    String name,
    Muscle muscle,
    Equipment equipment, {
    bool timed = false,
  }) async {
    final e = Exercise(
      'custom_${newId()}',
      name.trim(),
      muscle,
      equipment,
      timed: timed,
      custom: true,
    );
    _customEx.add(e);
    await _save();
    return e;
  }

  Future<void> upsertMeasurement(Measurement m) {
    _measures.removeWhere((x) => x.id == m.id);
    if (m.values.isNotEmpty) _measures.add(m);
    return _save();
  }

  Future<void> deleteMeasurement(String id) {
    _measures.removeWhere((x) => x.id == id);
    return _save();
  }

  /// Saves a new progress photo (image bytes are stored on the device).
  Future<ProgressPhoto> addPhoto(
    List<int> bytes,
    DateTime date,
    PhotoPose pose,
  ) async {
    final id = newId();
    final p = ProgressPhoto(id: id, date: date, pose: pose, file: '$id.jpg');
    await PhotoFiles.init();
    await PhotoFiles.save(p.file, bytes);
    _photos.add(p);
    await _save();
    return p;
  }

  Future<void> updatePhoto(ProgressPhoto p) {
    final i = _photos.indexWhere((x) => x.id == p.id);
    if (i >= 0) _photos[i] = p;
    return _save();
  }

  Future<void> deletePhoto(String id) async {
    final i = _photos.indexWhere((x) => x.id == id);
    if (i < 0) return;
    final p = _photos.removeAt(i);
    await _save();
    await PhotoFiles.delete(p.file);
  }

  /// Weigh-in closest to [day] within [maxDays], if any.
  BodyEntry? weighInNear(DateTime day, {int maxDays = 3}) {
    BodyEntry? best;
    var bestGap = maxDays + 1;
    for (final e in _body) {
      final gap = dayOf(e.date).difference(dayOf(day)).inDays.abs();
      if (gap < bestGap) {
        best = e;
        bestGap = gap;
      }
    }
    return best;
  }

  /// Latest value of a measure on or before [day] (within [maxDays]).
  double? measureNear(MeasureField f, DateTime day, {int maxDays = 7}) {
    double? best;
    var bestGap = maxDays + 1;
    for (final m in _measures) {
      final v = m[f];
      if (v == null) continue;
      final gap = dayOf(m.date).difference(dayOf(day)).inDays.abs();
      if (gap < bestGap) {
        best = v;
        bestGap = gap;
      }
    }
    return best;
  }

  /// Dated values of one measure, oldest first.
  List<(DateTime, double)> measureHistory(MeasureField f) => [
    for (final m in _measures.reversed)
      if (m[f] != null) (m.date, m[f]!),
  ];

  /// Sessions of one exercise, newest first.
  List<LiftLog> liftsFor(String exerciseId) =>
      _lifts.where((l) => l.exerciseId == exerciseId).toList();

  LiftLog? lastLift(String exerciseId) {
    for (final l in _lifts) {
      if (l.exerciseId == exerciseId) return l;
    }
    return null;
  }

  /// Body circumferences (measured where available, otherwise estimated).
  BodyMeasures get measures =>
      BodyMeasures.resolve(_profile!, currentWeight, _measures);

  /// Body fat %: last entered value, otherwise the U.S. Navy estimate from
  /// the latest neck / waist (/ hip) measurements.
  ({double pct, bool measured})? get bodyFat {
    for (final e in _measures) {
      final v = e[MeasureField.bodyFat];
      if (v != null) return (pct: v, measured: true);
    }
    final m = measures;
    if (m.estimated.contains('neck') || m.estimated.contains('waist')) {
      return null;
    }
    if (_profile!.sex == Sex.female && m.estimated.contains('hip')) return null;
    final v = Twin.navyBodyFat(
      sex: _profile!.sex,
      heightCm: _profile!.heightCm,
      neckCm: m.neck,
      waistCm: m.waist,
      hipCm: m.hip,
    );
    return v == null ? null : (pct: v, measured: false);
  }

  Future<void> resetAll() async {
    _profile = null;
    _body.clear();
    _workouts.clear();
    _food.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    _lifts.clear();
    _customEx.clear();
    _measures.clear();
    for (final p in _photos) {
      await PhotoFiles.delete(p.file);
    }
    _photos.clear();
    _tourDone = false;
    _plan.clear();
    for (final k in [
      _profileKey,
      _bodyKey,
      _workoutKey,
      _foodKey,
      _liftKey,
      _customExKey,
      _measureKey,
      _photoKey,
      _tourKey,
      _planKey,
    ]) {
      await prefs.remove(k);
    }
  }

  // ---- Derived values --------------------------------------------------

  /// Latest smoothed weight (falls back to last weigh-in / start weight).
  double get currentWeight {
    final t = Twin.trend(_body);
    if (t.isNotEmpty) return t.last.trend;
    return _profile?.startWeightKg ?? 0;
  }

  /// Most recent raw scale reading.
  double? get lastWeighIn => _body.isEmpty ? null : _body.first.weightKg;

  Calibration? get calibration => _profile == null
      ? null
      : Twin.calibrate(
          profile: _profile!,
          body: _body,
          food: _food,
          workouts: _workouts,
          now: now,
        );

  /// Everyday expenditure of the twin today (calibrated if possible).
  int get tdeeToday {
    final p = _profile!;
    final f = calibration?.factor ?? 1.0;
    return (Twin.tdee(p, currentWeight, now) * f).round();
  }

  /// Daily intake target: expenditure minus the planned deficit (or plus
  /// the planned surplus when gaining), never below the safe floor.
  int get calorieTarget {
    final p = _profile!;
    return math.max(Twin.minIntake(p.sex), tdeeToday + p.intakeOffset);
  }

  int intakeOn(DateTime day) =>
      _food.where((f) => sameDay(f.date, day)).fold(0, (s, f) => s + f.kcal);

  int burnedOn(DateTime day) => _workouts
      .where((w) => sameDay(w.date, day))
      .fold(0, (s, w) => s + w.kcal);

  /// Average intake on days that have food logged within the last [days].
  double? avgIntake({int days = 7}) {
    final from = dayOf(now).subtract(Duration(days: days - 1));
    final byDay = <DateTime, int>{};
    for (final f in _food) {
      final d = dayOf(f.date);
      if (d.isBefore(from)) continue;
      byDay[d] = (byDay[d] ?? 0) + f.kcal;
    }
    // Today is usually incomplete; leave it out if other days exist.
    if (byDay.length > 1) byDay.remove(dayOf(now));
    if (byDay.isEmpty) return null;
    return byDay.values.reduce((a, b) => a + b) / byDay.length;
  }

  /// Average workout burn per calendar day over the last [days].
  double avgWorkoutKcal({int days = 14}) {
    final from = dayOf(now).subtract(Duration(days: days - 1));
    final total = _workouts
        .where((w) => !dayOf(w.date).isBefore(from))
        .fold(0, (s, w) => s + w.kcal);
    return total / days;
  }

  int workoutMinutesThisWeek() {
    final today = dayOf(now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return _workouts
        .where((w) => !dayOf(w.date).isBefore(monday))
        .fold(0, (s, w) => s + w.minutes);
  }
}

/// Turns the circumferences older versions stored in weigh-ins into
/// measurement sessions (same id and date).
List<Measurement> measurementsFromWeighIns(List<BodyEntry> body) => [
  for (final e in body)
    if ({
          MeasureField.neck: e.neckCm,
          MeasureField.chest: e.chestCm,
          MeasureField.waist: e.waistCm,
          MeasureField.hip: e.hipCm,
          MeasureField.thighRight: e.thighCm,
          MeasureField.thighLeft: e.thighCm,
          MeasureField.armRight: e.armCm,
          MeasureField.armLeft: e.armCm,
          MeasureField.bodyFat: e.bodyFatPct,
        }
        case final m when m.values.any((v) => v != null))
      Measurement(
        id: 'm_${e.id}',
        date: e.date,
        values: {
          for (final x in m.entries)
            if (x.value != null) x.key: x.value!,
        },
      ),
];
