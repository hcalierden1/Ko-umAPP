import 'package:dijital_ikiz/data/store.dart';
import 'package:dijital_ikiz/main.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'tr_TR';
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('every tab renders without layout errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final store = TwinStore();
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
        startedAt: DateTime.now(),
      ),
      addFirstWeighIn: true,
    );
    await store.finishTour();
    await tester.pumpWidget(DijitalIkizApp(store: store));
    await tester.pump(const Duration(milliseconds: 100));

    final errors = <String>[];
    for (final tab in ['Kilo', 'Spor', 'Beslenme', 'Tahmin', 'Bugün']) {
      await tester.tap(find.text(tab).last);
      await tester.pump(const Duration(milliseconds: 300));
      final e = tester.takeException();
      if (e != null) errors.add('$tab: $e');
    }
    expect(errors, isEmpty);

    // Open the food sheet.
    await tester.tap(find.text('Beslenme').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Yemek ekle'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Yiyecek ara'), findsOneWidget);
  });
}
