import 'package:dijital_ikiz/data/turkish_dishes.dart';
import 'package:dijital_ikiz/logic/food_search.dart';
import 'package:dijital_ikiz/models/food_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every dish is self-consistent', () {
    final names = <String>{};
    for (final d in turkishDishes) {
      expect(names.add(d.name), isTrue, reason: 'duplicate ${d.name}');
      expect(d.portions, isNotEmpty, reason: d.name);
      final fromMacros = 4 * d.protein + 4 * d.carbs + 9 * d.fat;
      expect(
        (fromMacros - d.kcal).abs(),
        lessThanOrEqualTo(d.kcal * 0.2 + 15),
        reason: d.name,
      );
      for (final p in d.portions) {
        expect(p.$2, inInclusiveRange(4, 500), reason: '${d.name} ${p.$1}');
      }
    }
    expect(turkishDishes.length, greaterThan(130));
  });

  test('dish search: prefix match, portions, first portion as default', () {
    final r = searchDishes('merc');
    expect(r.first.name, 'Mercimek çorbası');
    expect(r.first.source, FoodSource.dish);
    expect(r.first.servingGrams, 250);
    expect(r.first.kcalPer100, inInclusiveRange(45, 65));
    expect(searchDishes('kofte').map((f) => f.name), contains('İçli köfte'));
    expect(searchDishes('borek').length, greaterThanOrEqualTo(5));
  });

  test('raw ingredients are searchable and labelled raw', () {
    final r = searchUsda('tavuk göğsü');
    final raw = r.firstWhere((f) => f.name == 'Tavuk göğsü (çiğ, derisiz)');
    expect(raw.kcalPer100, 120); // USDA FDC 171077
    expect(r.map((f) => f.name), contains('Tavuk göğsü (pişmiş, derisiz)'));
    expect(searchUsda('çiğ pirinç').first.name, contains('çiğ'));
    expect(
      searchUsda('kırmızı mercimek').map((f) => f.name),
      contains('Kırmızı mercimek (çiğ, kuru)'),
    );
  });
}
