import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../logic/kcal_check.dart';
import '../models/food_item.dart';

/// Parses Open Food Facts products (data licence: ODbL) into [FoodItem]s,
/// cross-checking each label's calories against its own nutrients.
class OffParser {
  /// Null when the product has no usable name or energy.
  static FoodItem? parse(Map<String, dynamic> p) {
    String s(String k) => (p[k] as String?)?.trim() ?? '';
    final name = [s('product_name_tr'), s('product_name')].firstWhere(
      (e) => e.isNotEmpty && !RegExp(r'^\d+$').hasMatch(e),
      orElse: () => '',
    );
    if (name.isEmpty) return null;
    final n = (p['nutriments'] as Map?)?.cast<String, dynamic>() ?? const {};
    double? num_(String k) {
      final v = n[k];
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.replaceAll(',', '.'));
      return null;
    }

    final kj =
        num_('energy-kj_100g') ??
        (n['energy_unit'] == 'kcal' ? null : num_('energy_100g'));
    var kcal = num_('energy-kcal_100g');
    if (kcal == null && kj != null) kcal = kj / 4.184;
    if (kcal == null) return null;
    final protein = num_('proteins_100g'),
        carbs = num_('carbohydrates_100g'),
        fat = num_('fat_100g');
    final errors = [
      for (final t in (p['data_quality_errors_tags'] as List?) ?? const [])
        '$t',
    ];
    final (check, note) = checkLabelEnergy(
      kcal: kcal,
      kj: num_('energy-kcal_100g') == null ? null : kj,
      protein: protein,
      carbs: carbs,
      fat: fat,
      fiber: num_('fiber_100g'),
      alcohol: num_('alcohol_100g'),
      polyols: num_('polyols_100g'),
      qualityErrors: errors,
    );
    final serving = p['serving_quantity'];
    final sg = serving is num
        ? serving.toDouble()
        : serving is String
        ? double.tryParse(serving)
        : null;
    return FoodItem(
      code: s('code'),
      name: name,
      brand: s('brands').split(',').first.trim(),
      kcalPer100: kcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
      servingGrams: (sg != null && sg > 0 && sg < 2000) ? sg : null,
      quantity: s('quantity'),
      source: FoodSource.off,
      check: check,
      checkNote: note,
    );
  }
}

class OffException implements Exception {
  final String message;
  const OffException(this.message);
  @override
  String toString() => message;
}

/// Minimal client for the public Open Food Facts API. No key needed.
/// Their fair-use limits are ~10 searches and ~100 product lookups per
/// minute, so the search screen debounces and throttles its requests.
class OpenFoodFacts {
  static const _fields =
      'code,product_name,product_name_tr,brands,nutriments,'
      'serving_quantity,quantity,data_quality_errors_tags';
  static const _host = 'world.openfoodfacts.org';

  final http.Client _client;
  OpenFoodFacts({http.Client? client}) : _client = client ?? http.Client();

  // Browsers refuse a custom User-Agent; elsewhere OFF asks apps to name
  // themselves.
  Map<String, String> get _headers =>
      kIsWeb ? const {} : const {'User-Agent': 'DijitalIkiz/1.0 (Flutter)'};

  Future<Map<String, dynamic>> _get(Uri uri) async {
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final r = await _client
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 404) return const {'status': 0};
        if (r.statusCode == 429) {
          throw const OffException(
            'Çok fazla arama yapıldı. Bir dakika bekleyip tekrar dene.',
          );
        }
        if (r.statusCode != 200) {
          last = OffException('Sunucu hatası (${r.statusCode})');
        } else {
          return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        }
      } on OffException {
        rethrow;
      } catch (e) {
        last = e;
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    debugPrint('Open Food Facts failed: $last');
    throw const OffException(
      'Open Food Facts\'e ulaşılamadı. İnternet bağlantını kontrol edip tekrar dene.',
    );
  }

  Future<List<FoodItem>> search(String query, {int pageSize = 30}) async {
    final uri = Uri.https(_host, '/cgi/search.pl', {
      'search_terms': query.trim(),
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '$pageSize',
      'fields': _fields,
    });
    final j = await _get(uri);
    final list = (j['products'] as List?) ?? const [];
    final out = <FoodItem>[];
    final seen = <String>{};
    for (final p in list) {
      final prod = OffParser.parse((p as Map).cast<String, dynamic>());
      if (prod != null &&
          seen.add('${prod.title.toLowerCase()}|${prod.kcalPer100!.round()}')) {
        out.add(prod);
      }
    }
    return out;
  }

  /// Null when the barcode is unknown or the product has no energy value.
  Future<FoodItem?> byBarcode(String code) async {
    final clean = code.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return null;
    final uri = Uri.https(_host, '/api/v2/product/$clean.json', {
      'fields': _fields,
    });
    final j = await _get(uri);
    if (j['status'] != 1 || j['product'] == null) return null;
    return OffParser.parse((j['product'] as Map).cast<String, dynamic>());
  }
}
