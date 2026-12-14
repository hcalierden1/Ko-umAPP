import 'dart:async';

import '../data/exercises.dart' show searchKey;
import '../data/usda_foods.dart';
import '../models/food_item.dart';
import '../services/open_food_facts.dart';

/// Home-cooked dishes have no single recipe, so these stay rough
/// per-portion averages and are labelled that way.
const homeDishes = <(String, int)>[
  ('Mercimek çorbası (1 kase)', 150),
  ('Ezogelin çorbası (1 kase)', 160),
  ('Tarhana çorbası (1 kase)', 130),
  ('Yayla çorbası (1 kase)', 140),
  ('Kuru fasulye (1 porsiyon)', 300),
  ('Etli nohut (1 porsiyon)', 330),
  ('Karnıyarık (1 porsiyon)', 350),
  ('Türlü (1 porsiyon)', 200),
  ('Zeytinyağlı sebze (1 porsiyon)', 180),
  ('Menemen (1 porsiyon)', 250),
  ('Sucuklu yumurta', 350),
  ('Köfte (4 adet)', 300),
  ('Mantı (1 porsiyon)', 550),
  ('Lahmacun', 250),
  ('Döner dürüm', 600),
  ('Kıymalı pide (1 adet)', 750),
  ('Su böreği (1 dilim)', 300),
  ('Poğaça (1 adet)', 250),
  ('Simit', 280),
  ('Baklava (2 dilim)', 330),
  ('Sütlaç (1 kase)', 260),
];

List<String> _tokens(String s) =>
    searchKey(s).split(' ').where((t) => t.isNotEmpty).toList();

/// Every typed word must be the start of some word of the item, so results
/// narrow with each letter: "çik gof" finds "Çikolatalı Gofret".
bool matchesQuery(String haystack, String query) {
  final q = _tokens(query);
  if (q.isEmpty) return false;
  final h = _tokens(haystack);
  return q.every((t) => h.any((w) => w.startsWith(t)));
}

int _rank(String name, String query) {
  final n = searchKey(name), q = searchKey(query);
  if (n == q) return 0;
  if (n.startsWith(q)) return 1;
  return 2;
}

String _hay(FoodItem f) => '${f.name} ${f.brand}';

List<FoodItem> _sorted(Iterable<FoodItem> items, String query) {
  final l = items.toList();
  l.sort((a, b) {
    final c = a.check.index.compareTo(b.check.index);
    if (c != 0) return c;
    final r = _rank(a.name, query).compareTo(_rank(b.name, query));
    if (r != 0) return r;
    return a.name.length.compareTo(b.name.length);
  });
  return l;
}

/// USDA basics matching [query], best first.
List<FoodItem> searchUsda(String query) {
  final out = <FoodItem>[];
  for (final f in usdaFoods) {
    if (matchesQuery('${f.name} ${f.aliases.join(' ')}', query)) {
      out.add(FoodItem.usda(f));
    }
  }
  return _sorted(out, query);
}

List<FoodItem> searchDishes(String query) => [
  for (final d in homeDishes)
    if (matchesQuery(d.$1, query))
      FoodItem(
        name: d.$1,
        portionKcal: d.$2,
        source: FoodSource.dish,
        check: KcalCheck.unverified,
        checkNote:
            'Tarife ve porsiyona göre ±%25 değişir. Kesin değer '
            'için malzemeleri tek tek ekle.',
      ),
];

/// The kind of product, which in Turkish names is usually the last word:
/// "Beyaz Çikolatalı **Gofret**", "Light **Süt**".
String productKind(String name) {
  final t = _tokens(
    name,
  ).where((w) => !RegExp(r'\d').hasMatch(w) && w.length > 2);
  return t.isEmpty ? '' : t.last;
}

/// A label can agree with itself and still be wrong, e.g. per-serving
/// numbers typed into the per-100 g fields. Such products stand out from
/// others of the same kind, so a value far from the median of at least
/// four verified peers is downgraded to "unverified".
List<FoodItem> flagOutliers(List<FoodItem> items, Iterable<FoodItem> pool) {
  final byKind = <String, List<double>>{};
  for (final p in pool) {
    if (p.check != KcalCheck.verified || p.kcalPer100 == null) continue;
    final k = productKind(p.name);
    if (k.isNotEmpty) byKind.putIfAbsent(k, () => []).add(p.kcalPer100!);
  }
  return [
    for (final p in items)
      () {
        final peers = byKind[productKind(p.name)];
        if (p.check != KcalCheck.verified ||
            peers == null ||
            peers.length < 5) {
          return p;
        }
        final s = [...peers]..sort();
        final median = s[s.length ~/ 2];
        final v = p.kcalPer100!;
        final off = (v - median).abs();
        if (off > 80 && off > median * 0.4) {
          return p.withCheck(
            KcalCheck.unverified,
            'Benzer ürünler ~${median.round()} kcal/100 g, bu ürün '
            '${v.round()} kcal. Porsiyon değeri 100 g yerine girilmiş '
            'olabilir.',
          );
        }
        return p;
      }(),
  ];
}

/// Results grouped for display.
class FoodResults {
  final List<FoodItem> recent, usda, products, dishes;

  /// Products hidden because their label contradicts itself.
  final int hidden;
  const FoodResults({
    this.recent = const [],
    this.usda = const [],
    this.products = const [],
    this.dishes = const [],
    this.hidden = 0,
  });
  bool get isEmpty =>
      recent.isEmpty && usda.isEmpty && products.isEmpty && dishes.isEmpty;
}

/// Search-as-you-type over local data plus Open Food Facts.
///
/// Local sources are filtered on every keystroke. Open Food Facts only
/// matches whole words and allows ~10 searches a minute, so the remote call
/// waits for a short pause in typing, is spaced out, and every product it
/// has ever returned is kept and filtered locally as the query narrows.
class FoodSearchController {
  final OpenFoodFacts api;
  final List<FoodItem> Function() recent;
  final void Function() onChanged;
  final Duration debounce, minGap;

  FoodSearchController({
    required this.api,
    required this.recent,
    required this.onChanged,
    this.debounce = const Duration(milliseconds: 550),
    this.minGap = const Duration(seconds: 6),
  });

  /// Every product seen this session, by barcode or title.
  static final Map<String, FoodItem> productCache = {};
  static final Set<String> _asked = {};

  String _query = '';
  Timer? _timer;
  DateTime? _lastCall;
  int _inFlight = 0;
  String? error;

  bool get loading => _inFlight > 0 || (_timer?.isActive ?? false);
  String get query => _query;

  FoodResults get results {
    final q = _query;
    if (_tokens(q).isEmpty) return const FoodResults();
    final seen = <String>{};
    final products = <FoodItem>[];
    var hidden = 0;
    for (final p in productCache.values) {
      if (!matchesQuery(_hay(p), q)) continue;
      if (p.check == KcalCheck.inconsistent) {
        hidden++;
      } else if (seen.add(p.title.toLowerCase())) {
        products.add(p);
      }
    }
    return FoodResults(
      recent: [
        for (final r in recent())
          if (matchesQuery(r.name, q)) r,
      ].take(5).toList(),
      usda: searchUsda(q),
      products: _sorted(
        flagOutliers(products, productCache.values),
        q,
      ).take(40).toList(),
      dishes: searchDishes(q),
      hidden: hidden,
    );
  }

  void setQuery(String text) {
    _query = text;
    error = null;
    _timer?.cancel();
    final key = searchKey(text);
    if (key.length >= 3 && !_asked.contains(key)) {
      _timer = Timer(debounce, _fire);
    }
    onChanged();
  }

  void _fire() {
    final last = _lastCall;
    if (last != null) {
      final wait = minGap - DateTime.now().difference(last);
      if (wait > Duration.zero) {
        _timer = Timer(wait, _fire);
        return;
      }
    }
    _remote(_query);
  }

  Future<void> _remote(String text) async {
    final key = searchKey(text);
    if (key.length < 3 || _asked.contains(key)) return;
    _asked.add(key);
    _lastCall = DateTime.now();
    _inFlight++;
    onChanged();
    try {
      var found = await api.search(text);
      // The last word may still be half-typed: search the finished words
      // and let the local prefix filter narrow them down.
      final words = _tokens(text);
      if (found.isEmpty && words.length > 1) {
        final head = text.trim().substring(0, text.trim().lastIndexOf(' '));
        if (_asked.add(searchKey(head))) found = await api.search(head);
      }
      for (final p in found) {
        productCache[p.code.isNotEmpty ? p.code : p.title] = p;
      }
    } on OffException catch (e) {
      _asked.remove(key);
      if (searchKey(_query) == key) error = e.message;
    } finally {
      _inFlight--;
      onChanged();
    }
  }

  /// Searches right away (keyboard "search" button), ignoring the pause.
  void submit() {
    _timer?.cancel();
    _remote(_query);
  }

  void dispose() => _timer?.cancel();
}
