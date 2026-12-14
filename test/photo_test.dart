import 'dart:io';
import 'dart:typed_data';

import 'package:dijital_ikiz/data/store.dart';
import 'package:dijital_ikiz/models/measurement.dart';
import 'package:dijital_ikiz/models/models.dart';
import 'package:dijital_ikiz/models/photo.dart';
import 'package:dijital_ikiz/screens/photos_screen.dart';
import 'package:dijital_ikiz/services/photo_files.dart';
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

// 1x1 PNG.
final png = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xCF,
  0xC0,
  0xF0,
  0x1F,
  0x00,
  0x05,
  0x00,
  0x01,
  0xFF,
  0x89,
  0x99,
  0x3D,
  0x1D,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

void main() {
  late Directory dir;
  setUpAll(() async {
    Intl.defaultLocale = 'tr_TR';
    await initializeDateFormatting('tr_TR');
  });
  setUp(() {
    dir = Directory.systemTemp.createTempSync('photos');
    PhotoFiles.debugDir = dir.path;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  File imageOf(ProgressPhoto p) =>
      File('${dir.path}/progress_photos/${p.file}');

  test('photos: add, edit, delete, persist and reset', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TwinStore(clock: () => DateTime(2026, 12, 13, 9));
    await store.load();
    await store.setProfile(profile, addFirstWeighIn: true);

    final a = await store.addPhoto(png, DateTime(2026, 11, 1), PhotoPose.front);
    final b = await store.addPhoto(png, DateTime(2026, 12, 1), PhotoPose.side);
    expect(store.photos.map((p) => p.id), [b.id, a.id], reason: 'newest first');
    expect(imageOf(a).existsSync(), isTrue);

    await store.updatePhoto(b.copyWith(pose: PhotoPose.front));
    final again = TwinStore();
    await again.load();
    expect(again.photos.length, 2);
    expect(again.photos.first.pose, PhotoPose.front);

    await again.deletePhoto(a.id);
    expect(imageOf(a).existsSync(), isFalse);
    expect(again.photos.single.id, b.id);

    // A record whose image vanished is dropped on load.
    imageOf(b).deleteSync();
    final third = TwinStore();
    await third.load();
    expect(third.photos, isEmpty);

    final c = await third.addPhoto(png, DateTime(2026, 12, 2), PhotoPose.back);
    await third.resetAll();
    expect(imageOf(c).existsSync(), isFalse);
    for (final s in [store, again, third]) {
      s.dispose();
    }
  });

  test('weight and waist near a date', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TwinStore(clock: () => DateTime(2026, 12, 13, 9));
    await store.load();
    await store.setProfile(profile, addFirstWeighIn: false);
    await store.upsertBody(
      BodyEntry(id: 'w', date: DateTime(2026, 12, 2, 8), weightKg: 92.4),
    );
    await store.upsertMeasurement(
      Measurement(
        id: 'm',
        date: DateTime(2026, 11, 28),
        values: {MeasureField.waist: 99},
      ),
    );
    expect(store.weighInNear(DateTime(2026, 12, 4))?.weightKg, 92.4);
    expect(store.weighInNear(DateTime(2026, 12, 9)), isNull);
    expect(store.measureNear(MeasureField.waist, DateTime(2026, 12, 4)), 99);
    store.dispose();
  });

  testWidgets('card, compare screen and viewer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = TwinStore(clock: () => DateTime(2026, 12, 13, 9));
    await tester.runAsync(() async {
      await store.load();
      await store.setProfile(profile, addFirstWeighIn: false);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: [PhotosCard(store: store)]),
        ),
      ),
    );
    expect(find.text('İlerleme fotoğrafları'), findsOneWidget);
    expect(find.text('Karşılaştır'), findsNothing);

    await tester.runAsync(() async {
      await store.addPhoto(png, DateTime(2026, 11, 1), PhotoPose.front);
      await store.addPhoto(png, DateTime(2026, 12, 12), PhotoPose.front);
      await store.upsertBody(
        BodyEntry(id: 'w0', date: DateTime(2026, 11, 1), weightKg: 95),
      );
      await store.upsertBody(
        BodyEntry(id: 'w1', date: DateTime(2026, 12, 12), weightKg: 92.1),
      );
    });
    await tester.pump();
    expect(find.text('Tümü (2)'), findsOneWidget);

    await tester.tap(find.text('Karşılaştır'));
    await tester.pumpAndSettle();
    expect(find.text('Önce / sonra'), findsOneWidget);
    expect(find.text('41 gün'), findsOneWidget);
    expect(find.text('−2,9 kg'), findsOneWidget);
  });
}
