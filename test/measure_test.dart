import 'dart:convert';

import 'package:dijital_ikiz/data/store.dart';
import 'package:dijital_ikiz/models/measurement.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:dijital_ikiz/screens/measure_screen.dart';
import 'package:dijital_ikiz/screens/progress_chart.dart';
import 'package:dijital_ikiz/widgets/xy_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

final profile = Profile(
  name: 'Test',
  sex: Sex.male,
  birthDate: DateTime(1995),
  heightCm: 180,
  startWeightKg: 95,
  goalWeightKg: 85,
  activity: Activity.light,
  plannedDeficit: 500,
  startedAt: DateTime(2026, 1, 1),
);

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'tr_TR';
    await initializeDateFormatting('tr_TR');
  });

  test('measurements: add, edit, delete, history and persistence', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 13, 9);
    final store = TwinStore(clock: () => now);
    await store.load();
    await store.setProfile(profile, addFirstWeighIn: true);

    await store.upsertMeasurement(
      Measurement(
        id: 'a',
        date: DateTime(2026, 11, 1),
        values: {MeasureField.waist: 104, MeasureField.neck: 41},
      ),
    );
    await store.upsertMeasurement(
      Measurement(
        id: 'b',
        date: DateTime(2026, 12, 1),
        values: {MeasureField.waist: 100, MeasureField.calfRight: 40},
      ),
    );

    expect(store.measurements.first.id, 'b', reason: 'newest first');
    expect(store.measureHistory(MeasureField.waist), [
      (DateTime(2026, 11, 1), 104.0),
      (DateTime(2026, 12, 1), 100.0),
    ]);
    // Latest measured value wins; neck comes from the older session.
    expect(store.measures.waist, 100);
    expect(store.measures.neck, 41);
    expect(store.bodyFat, isNotNull, reason: 'Navy estimate from neck + waist');

    // Edit, then delete.
    await store.upsertMeasurement(
      Measurement(
        id: 'b',
        date: DateTime(2026, 12, 1),
        values: {MeasureField.waist: 99},
      ),
    );
    expect(store.measures.waist, 99);
    expect(store.measureHistory(MeasureField.calfRight), isEmpty);

    final again = TwinStore(clock: () => now);
    await again.load();
    expect(again.measurements.length, 2);
    expect(again.measures.waist, 99);

    await again.deleteMeasurement('b');
    expect(again.measures.waist, 104);
    store.dispose();
    again.dispose();
  });

  test('old weigh-ins with circumferences are migrated once', () async {
    final old = BodyEntry(
      id: 'x',
      date: DateTime(2026, 10, 5),
      weightKg: 96,
      waistCm: 105,
      hipCm: 108,
      bodyFatPct: 28,
    );
    SharedPreferences.setMockInitialValues({
      'flutter.profile_v1': jsonEncode(profile.toJson()),
      'flutter.body_v1': jsonEncode([
        old.toJson(),
        BodyEntry(
          id: 'y',
          date: DateTime(2026, 10, 6),
          weightKg: 95.5,
        ).toJson(),
      ]),
    });
    final store = TwinStore();
    await store.load();
    expect(store.measurements.length, 1);
    final m = store.measurements.single;
    expect(m.date, old.date);
    expect(m[MeasureField.waist], 105);
    expect(m[MeasureField.hip], 108);
    expect(m[MeasureField.bodyFat], 28);
    expect(store.bodyFat!.pct, 28);

    // Deleting it must stick: no re-migration on the next start.
    await store.deleteMeasurement(m.id);
    final again = TwinStore();
    await again.load();
    expect(again.measurements, isEmpty);
    store.dispose();
    again.dispose();
  });

  testWidgets('measure sheet saves only filled fields and shows previous', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = TwinStore(clock: () => DateTime(2026, 12, 13, 9));
    await store.load();
    await store.setProfile(profile, addFirstWeighIn: true);
    await store.upsertMeasurement(
      Measurement(
        id: 'a',
        date: DateTime(2026, 11, 1),
        values: {MeasureField.waist: 104},
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [MeasurementsCard(store: store)]),
        ),
      ),
    );
    expect(find.text('Vücut ölçüleri'), findsOneWidget);
    expect(find.textContaining('yeniden ölçme zamanı'), findsOneWidget);

    await tester.tap(find.text('Ölçü ekle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Önceki: 104 cm'), findsOneWidget);

    // Nothing filled → error, nothing saved.
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('En az bir ölçü gir.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Bel'), '101,5');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(store.measurements.length, 2);
    expect(store.measurements.first.values, {MeasureField.waist: 101.5});
    expect(find.text('−2,5 cm'), findsOneWidget);
    store.dispose();
  });

  testWidgets('progress chart: weight, one measure, compare', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = TwinStore(clock: () => DateTime(2026, 12, 13, 9));
    await store.load();
    await store.setProfile(profile, addFirstWeighIn: true);
    for (final (i, w) in [(30, 96.0), (20, 95.0), (10, 94.2)]) {
      await store.upsertBody(
        BodyEntry(
          id: 'w$i',
          date: DateTime(2026, 12, 13).subtract(Duration(days: i)),
          weightKg: w,
        ),
      );
    }
    await store.upsertMeasurement(
      Measurement(
        id: 'a',
        date: DateTime(2026, 11, 1),
        values: {MeasureField.waist: 104},
      ),
    );
    await store.upsertMeasurement(
      Measurement(
        id: 'b',
        date: DateTime(2026, 12, 1),
        values: {MeasureField.waist: 100},
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [ProgressChartCard(store: store)]),
        ),
      ),
    );
    expect(find.text('Değişim grafiği'), findsOneWidget);
    var chart = tester.widget<XyChart>(find.byType(XyChart));
    expect(chart.unit, 'kg');
    expect(chart.goal, 85);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Bel'));
    await tester.pump();
    chart = tester.widget<XyChart>(find.byType(XyChart));
    expect(chart.unit, 'cm');
    expect([for (final p in chart.series.single.points) p.value], [104, 100]);
    // Touching the chart must not throw (readout is painted).
    await tester.tap(find.byType(XyChart));
    await tester.pump();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Karşılaştır'));
    await tester.pump();
    chart = tester.widget<XyChart>(find.byType(XyChart));
    expect(chart.unit, '%');
    final waist = chart.series.firstWhere((s) => s.label == 'Bel');
    expect(waist.points.last.value, closeTo(-3.85, 0.01));
    expect(tester.takeException(), isNull);
    store.dispose();
  });

  test('old single limb value becomes right and left', () {
    final m = Measurement.fromJson({
      'id': 'x',
      'date': '2026-01-01T00:00:00.000',
      'values': {'arm': 35, 'thigh': 58.5, 'waist': 90},
    });
    expect(m[MeasureField.armRight], 35);
    expect(m[MeasureField.armLeft], 35);
    expect(m[MeasureField.thighLeft], 58.5);
    expect(m[MeasureField.calfRight], isNull);
    final back = Measurement.fromJson(m.toJson());
    expect(back[MeasureField.thighRight], 58.5);
  });
}
