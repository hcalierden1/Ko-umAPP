/// A basic food from USDA FoodData Central (lab-analysed, public domain).
class GenericFood {
  final int fdcId;
  final String name;

  /// The USDA description, so the value can be traced back.
  final String usdaName;

  /// Per 100 g.
  final double kcal, protein, carbs, fat;
  final List<String> aliases;

  /// Household measures in grams, e.g. ('1 dilim', 29).
  final List<(String, double)> portions;

  const GenericFood(
    this.fdcId,
    this.name,
    this.usdaName, {
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.aliases = const [],
    this.portions = const [],
  });
}

/// A Turkish dish: per-100 g values computed from a standard home recipe
/// (tool/dishes) from USDA ingredient values, with the usual
/// portions in grams.
class Dish {
  final String name;
  final double kcal, protein, carbs, fat;
  final List<(String, double)> portions;
  final List<String> aliases;
  const Dish(
    this.name,
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.portions, {
    this.aliases = const [],
  });
}

enum FoodSource {
  usda('USDA FoodData Central'),
  off('Open Food Facts'),
  recent('Son yediklerin'),
  dish('Türk yemeği (ev tarifinden hesaplandı)');

  final String label;
  const FoodSource(this.label);
}

/// How far a calorie value can be trusted.
enum KcalCheck {
  /// Lab-analysed, or the label's kcal agrees with its own protein, carbs
  /// and fat.
  verified,

  /// Not enough data on the label to cross-check.
  unverified,

  /// The label contradicts itself (kcal vs macros, kcal vs kJ, impossible
  /// amounts). Never offered without a warning.
  inconsistent,
}

/// Anything the food search can return.
class FoodItem {
  final String name;
  final String brand;

  /// Per 100 g / 100 ml; null for whole dishes known only per portion.
  final double? kcalPer100;

  /// Calories of one portion when [kcalPer100] is unknown.
  final int? portionKcal;

  final double? protein, carbs, fat;
  final double? servingGrams;
  final String quantity;
  final List<(String, double)> portions;
  final FoodSource source;
  final KcalCheck check;

  /// Why [check] is what it is, in Turkish.
  final String checkNote;

  /// Barcode or FDC id.
  final String code;

  const FoodItem({
    required this.name,
    this.brand = '',
    this.kcalPer100,
    this.portionKcal,
    this.protein,
    this.carbs,
    this.fat,
    this.servingGrams,
    this.quantity = '',
    this.portions = const [],
    required this.source,
    required this.check,
    this.checkNote = '',
    this.code = '',
  });

  String get title => brand.isEmpty ? name : '$name · $brand';

  FoodItem withCheck(KcalCheck check, String note) => FoodItem(
    name: name,
    brand: brand,
    kcalPer100: kcalPer100,
    portionKcal: portionKcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    servingGrams: servingGrams,
    quantity: quantity,
    portions: portions,
    source: source,
    check: check,
    checkNote: note,
    code: code,
  );

  factory FoodItem.dish(Dish d) => FoodItem(
    name: d.name,
    kcalPer100: d.kcal,
    protein: d.protein,
    carbs: d.carbs,
    fat: d.fat,
    portions: d.portions,
    servingGrams: d.portions.first.$2,
    source: FoodSource.dish,
    check: KcalCheck.unverified,
    checkNote:
        'Standart ev tarifinden, malzemelerin USDA laboratuvar değerleriyle '
        'hesaplandı. Yağ ve şeker miktarına göre ±%20 değişebilir.',
  );

  factory FoodItem.usda(GenericFood f) => FoodItem(
    name: f.name,
    kcalPer100: f.kcal,
    protein: f.protein,
    carbs: f.carbs,
    fat: f.fat,
    portions: f.portions,
    servingGrams: f.portions.isEmpty ? null : f.portions.first.$2,
    source: FoodSource.usda,
    check: KcalCheck.verified,
    checkNote: 'Laboratuvar analizi (USDA, FDC ${f.fdcId}: ${f.usdaName})',
    code: '${f.fdcId}',
  );
}
