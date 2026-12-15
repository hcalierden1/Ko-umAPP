import 'package:dijital_ikiz/data/store.dart';
import 'package:dijital_ikiz/main.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:dijital_ikiz/screens/sport_calendar.dart';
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

  testWidgets('sport calendar shows a week with the moves of each day', (
    tester,
  ) async {
    phone(tester);
    final now = DateTime(2026, 12, 16, 9); // Wednesday
    final store = await _store(now);
    await store.finishTour();
    final monday = weekStart(now);
    expect(monday, DateTime(2026, 12, 14));
    await store.upsertLift(
      LiftLog(
        id: 'a',
        date: monday.add(const Duration(hours: 12)),
        exerciseId: store.exercises.first.id,
        sets: const [LiftSet(40, 10), LiftSet(40, 8)],
      ),
    );
    await tester.pumpWidget(DijitalIkizApp(store: store));
    await tester.pump();
    await tester.tap(find.text('Spor').last);
    await tester.pumpAndSettle();

    expect(find.text('Bu hafta'), findsOneWidget);
    expect(
      find.textContaining('Pazartesi', findRichText: true),
      findsOneWidget,
    );
    expect(find.text(store.exercises.first.name), findsOneWidget);
    expect(find.textContaining('2 set'), findsOneWidget);
    expect(find.text('1 gün spor · 1 hareket'), findsOneWidget);

    await tester.tap(find.byTooltip('Önceki hafta'));
    await tester.pump();
    expect(find.text('Geçen hafta'), findsOneWidget);
    expect(find.text(store.exercises.first.name), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
