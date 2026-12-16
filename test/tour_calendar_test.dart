import 'package:dijital_ikiz/data/store.dart';
import 'package:dijital_ikiz/main.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:dijital_ikiz/widgets/tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<TwinStore> _store(DateTime now) async {
  SharedPreferences.setMockInitialValues({});
  final store = TwinStore(clock: () => now);
  await store.load();
  await store.setProfile(
    Profile(
      name: 'Test',
      sex: Sex.male,
      birthDate: DateTime(1995),
      heightCm: 180,
      startWeightKg: 95,
      goalWeightKg: 85,
      activity: Activity.light,
      plannedDeficit: 500,
      startedAt: now,
    ),
    addFirstWeighIn: true,
  );
  return store;
}

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'tr_TR';
    await initializeDateFormatting('tr_TR');
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(375 * 3, 812 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  testWidgets('first run guide: steps through tabs, skip closes it', (
    tester,
  ) async {
    phone(tester);
    final store = await _store(DateTime(2026, 12, 16, 9));
    await tester.pumpWidget(DijitalIkizApp(store: store));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(tourSteps.first.title), findsOneWidget);
    await tester.tap(find.text('İleri'));
    await tester.pump();
    await tester.tap(find.text('İleri'));
    await tester.pump();
    expect(find.text('2/${tourSteps.length}'), findsNothing);
    expect(find.text('3/${tourSteps.length}'), findsOneWidget);

    await tester.tap(find.text('Atla'));
    await tester.pump();
    expect(find.byType(TourOverlay), findsNothing);
    expect(store.tourDone, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('tour_done_v1'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekly program: fixed weekdays, add and remove moves', (
    tester,
  ) async {
    phone(tester);
    final now = DateTime(2026, 12, 16, 9); // Wednesday
    final store = await _store(now);
    await store.finishTour();
    final ex = store.exercises.first;
    await store.addToPlan(DateTime.monday, ex.id);
    await store.addToPlan(DateTime.monday, ex.id); // no duplicates
    await store.addToPlan(DateTime.wednesday, ex.id);
    await store.upsertLift(
      LiftLog(
        id: 'a',
        date: now,
        exerciseId: ex.id,
        sets: const [LiftSet(40, 10), LiftSet(40, 8)],
      ),
    );
    expect(store.planFor(DateTime.monday), [ex.id]);

    await tester.pumpWidget(DijitalIkizApp(store: store));
    await tester.pump();
    await tester.tap(find.text('Spor').last);
    await tester.pumpAndSettle();

    expect(find.text('Haftalık programın'), findsOneWidget);
    expect(find.text('Bu hafta'), findsNothing);
    expect(find.byTooltip('Önceki hafta'), findsNothing);
    expect(find.text(ex.name), findsNWidgets(2));
    expect(find.textContaining('Bugün: '), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.textContaining('Haftada 2 gün'), findsOneWidget);

    await tester.tap(find.byTooltip('Programdan çıkar').first);
    await tester.pumpAndSettle();
    expect(store.planFor(DateTime.monday), isEmpty);
    expect(find.text(ex.name), findsOneWidget);

    // The program survives a restart.
    final again = TwinStore(clock: () => now);
    await again.load();
    expect(again.planFor(DateTime.wednesday), [ex.id]);
    expect(again.planFor(DateTime.monday), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
