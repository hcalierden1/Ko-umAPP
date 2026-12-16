import 'dart:convert';

import 'package:dijital_ikiz/data/usda_foods.dart';
import 'package:dijital_ikiz/logic/food_search.dart';
import 'package:dijital_ikiz/logic/kcal_check.dart';
import 'package:dijital_ikiz/models/food_item.dart';
import 'package:dijital_ikiz/services/open_food_facts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('parses kcal, Turkish name, brand, serving and verifies it', () {
    final p = OffParser.parse({
      'code': '8690504028536',
      'product_name': 'Dido',
      'product_name_tr': 'Dido Sütlü Çikolatalı Gofret',
      'brands': 'Ülker, Yıldız',
      'quantity': '35 G',
      'serving_quantity': 35,
      'nutriments': {
        'energy-kcal_100g': 529,
        'proteins_100g': 6.4,
        'carbohydrates_100g': 60,
        'fat_100g': 29,
      },
    })!;
    expect(p.name, 'Dido Sütlü Çikolatalı Gofret');
    expect(p.brand, 'Ülker');
    expect(p.kcalPer100, 529);
    expect(p.servingGrams, 35);
    expect(p.check, KcalCheck.verified); // 4·6.4 + 4·60 + 9·29 = 526.6
  });

  test('falls back to kJ and rejects products without energy', () {
    final p = OffParser.parse({
      'product_name': 'Ayran',
      'nutriments': {'energy_100g': 167.36},
    })!;
    expect(p.kcalPer100, closeTo(40, 0.01));
    expect(p.check, KcalCheck.unverified);
    expect(OffParser.parse({'product_name': 'X', 'nutriments': {}}), isNull);
    expect(
      OffParser.parse({
        'nutriments': {'energy-kcal_100g': 100},
      }),
      isNull,
    );
  });

  group('label energy check', () {
    test('Coca-Cola: 44 kcal from 10.9 g sugar is consistent', () {
      expect(
        checkLabelEnergy(kcal: 44, kj: 185, protein: 0, carbs: 10.9, fat: 0).$1,
        KcalCheck.verified,
      );
    });
    test('EU fibre factor is accepted', () {
      // 4·14 + 4·53 + 9·7.5 + 2·13 = 361.5
      expect(
        checkLabelEnergy(
          kcal: 360,
          kj: 1516,
          protein: 14,
          carbs: 53,
          fat: 7.5,
          fiber: 13,
        ).$1,
        KcalCheck.verified,
      );
    });
    test('kcal contradicting kJ and macros is rejected', () {
      // kJ says 592 kcal, macros say 557–595, label says 519.
      expect(
        checkLabelEnergy(
          kcal: 519,
          kj: 2475.9,
          protein: 8.7,
          carbs: 54,
          fat: 34,
          fiber: 19,
        ).$1,
        KcalCheck.inconsistent,
      );
    });
    test('a kJ typo is forgiven when macros confirm kcal', () {
      expect(
        checkLabelEnergy(kcal: 55, kj: 263, protein: 3, carbs: 3.7, fat: 3).$1,
        KcalCheck.verified,
      );
    });
    test('impossible nutrients are rejected', () {
      expect(
        checkLabelEnergy(kcal: 463, protein: 7.6, carbs: 365, fat: 67).$1,
        KcalCheck.inconsistent,
      );
      expect(
        checkLabelEnergy(kcal: 0, protein: 10, carbs: 20, fat: 5).$1,
        KcalCheck.inconsistent,
      );
    });
  });

  test('USDA table: every kcal matches its own macros', () {
    for (final f in usdaFoods) {
      if (f.name.startsWith('Rakı') ||
          f.name.contains('şarap') ||
          f.name == 'Bira') {
        continue; // alcohol is not listed among the macros
      }
      final c = 4 * f.protein + 4 * f.carbs + 9 * f.fat;
      expect((c - f.kcal).abs(), lessThan(f.kcal * 0.15 + 16), reason: f.name);
    }
  });

  test('search narrows with every letter, Turkish letters optional', () {
    expect(matchesQuery('Çikolatalı Gofret Ülker', 'cik gof'), isTrue);
    expect(matchesQuery('Çikolatalı Gofret Ülker', 'ülk'), isTrue);
    expect(matchesQuery('Çikolatalı Gofret', 'gofx'), isFalse);
    expect(searchUsda('yum'), isNotEmpty);
    expect(
      searchUsda('yum').every((f) => f.check == KcalCheck.verified),
      isTrue,
    );
    expect(
      searchUsda('tavuk g').map((f) => f.name),
      containsAll([
        'Tavuk göğsü (pişmiş, derisiz)',
        'Tavuk göğsü (çiğ, derisiz)',
      ]),
    );
    expect(searchUsda('ceviz').single.kcalPer100, 654);
  });

  test('typing: no remote call per letter, one after a pause', () async {
    var calls = 0;
    Map<String, dynamic> prod(String code, String name, double kcal) => {
      'code': code,
      'product_name': name,
      'brands': code == '1' ? 'Ülker' : '',
      'nutriments': {
        'energy-kcal_100g': kcal,
        'proteins_100g': 6.5,
        'carbohydrates_100g': 58,
        'fat_100g': 31,
      },
    };
    final api = OpenFoodFacts(
      client: MockClient((req) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'products': [
                prod('1', 'Çikolatalı Gofret', 543),
                prod('2', 'Gofret Bozuk', 100),
              ],
            }),
          ),
          200,
        );
      }),
    );
    FoodSearchController.productCache.clear();
    final c = FoodSearchController(
      api: api,
      recent: () => const [],
      onChanged: () {},
      debounce: const Duration(milliseconds: 20),
      minGap: Duration.zero,
    );
    for (final t in ['g', 'go', 'gof', 'gofr', 'gofre', 'gofret']) {
      c.setQuery(t);
    }
    expect(calls, 0);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(calls, 1);
    final r = c.results;
    expect(r.products.single.brand, 'Ülker');
    expect(r.hidden, 1); // the 100 kcal label contradicts its macros
    c.setQuery('gofret ülk'); // narrowed locally, instantly
    expect(c.results.products.single.code, '1');
    c.dispose();
  });

  test('a self-consistent but per-serving label is caught by its peers', () {
    FoodItem w(String name, double kcal) => FoodItem(
      name: name,
      kcalPer100: kcal,
      source: FoodSource.off,
      check: KcalCheck.verified,
    );
    final pool = [
      w('Çikolatalı Gofret', 543),
      w('Kakaolu Gofret', 520),
      w('Gofret coconut', 534),
      w('Sarelle Gofret', 572),
      w('Fındıklı Gofret 39 g', 510),
      w('Beyaz Çikolatalı Gofret', 197),
      w('Light Süt', 46),
    ];
    final out = flagOutliers(pool, pool);
    expect(out[5].check, KcalCheck.unverified);
    expect(out.where((p) => p.check == KcalCheck.verified).length, 6);
    expect(productKind('Fındıklı Gofret 39 g'), 'gofret');
  });

  test('barcode lookup and unknown barcode', () async {
    final api = OpenFoodFacts(
      client: MockClient((req) async {
        if (req.url.path.contains('8690504028536')) {
          return http.Response(
            jsonEncode({
              'status': 1,
              'product': {
                'product_name': 'Dido',
                'nutriments': {'energy-kcal_100g': 529},
              },
            }),
            200,
          );
        }
        return http.Response('{"status":0}', 404);
      }),
    );
    expect((await api.byBarcode('8690504028536'))!.kcalPer100, 529);
    expect(await api.byBarcode('1234567890123'), isNull);
  });
}
