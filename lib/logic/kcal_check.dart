import '../models/food_item.dart';

/// Cross-checks a label's energy against its own nutrients.
///
/// Label energy is computed from the nutrients with fixed factors (EU
/// Regulation 1169/2011 Annex XIV, mirrored by the Turkish Food Codex; US
/// 21 CFR 101.9): protein 4, carbohydrate 4, fat 9, alcohol 7, fibre 2 (EU
/// labels list fibre apart from carbs), polyols 2.4 kcal/g. Only rounding
/// and the US option of food-specific factors make a label differ, so a
/// value within 10 % (or 12 kcal for very light foods) is consistent.
(KcalCheck, String) checkLabelEnergy({
  required double kcal,
  double? kj,
  double? protein,
  double? carbs,
  double? fat,
  double? fiber,
  double? alcohol,
  double? polyols,
  List<String> qualityErrors = const [],
}) {
  if (kcal < 0 || kcal > 900) {
    return (KcalCheck.inconsistent, '100 g için ${kcal.round()} kcal olamaz.');
  }
  final kjKcal = (kj != null && kj > 0) ? kj / 4.184 : null;
  final kjDisagrees =
      kjKcal != null && kcal > 5 && (kjKcal - kcal).abs() > kcal * 0.05 + 2;

  if (protein == null || carbs == null || fat == null) {
    // Nothing to cross-check with: only obvious contradictions are caught.
    if (kjDisagrees) {
      return (
        KcalCheck.inconsistent,
        'Etiketteki kJ (${kj!.round()}) ile kcal (${kcal.round()}) birbirini tutmuyor.',
      );
    }
    final flagged = qualityErrors.any(
      (t) => t.contains('energy') && !t.contains('serving'),
    );
    if (flagged) {
      return (
        KcalCheck.inconsistent,
        'Open Food Facts bu ürünün enerji değerini hatalı olarak işaretlemiş.',
      );
    }
    return (
      KcalCheck.unverified,
      'Etikette protein/karbonhidrat/yağ eksik; kalori doğrulanamadı.',
    );
  }

  final grams = protein + carbs + fat + (fiber ?? 0);
  if ([protein, carbs, fat].any((v) => v < 0) || grams > 101) {
    return (
      KcalCheck.inconsistent,
      'Besin değerleri toplamı 100 g\'ı aşıyor (${grams.round()} g); veri hatalı.',
    );
  }

  final base = 4 * protein + 4 * carbs + 9 * fat + 7 * (alcohol ?? 0);
  final f = fiber ?? 0, pol = polyols ?? 0;
  final candidates = [
    base,
    base + 2 * f,
    base - 1.6 * pol,
    base + 2 * f - 1.6 * pol,
  ];
  (double, double) closest(double v) {
    var best = double.infinity, at = base;
    for (final c in candidates) {
      final d = (v - c).abs();
      if (d < best) {
        best = d;
        at = c;
      }
    }
    return (best, at);
  }

  final (diff, computed) = closest(kcal);
  // When kJ and kcal disagree, the nutrients decide which one is the typo.
  if (kjDisagrees && closest(kjKcal).$1 < diff) {
    return (
      KcalCheck.inconsistent,
      'Etikette ${kcal.round()} kcal yazıyor ama kJ değeri ve makrolar '
          '~${kjKcal.round()} kcal gösteriyor.',
    );
  }
  final tol = kcal * 0.10 < 12 ? 12.0 : kcal * 0.10;
  if (diff <= tol) {
    return (
      KcalCheck.verified,
      'Etiketteki ${kcal.round()} kcal, protein/karbonhidrat/yağdan hesaplanan '
          '${computed.round()} kcal ile uyumlu.',
    );
  }
  return (
    KcalCheck.inconsistent,
    'Etikette ${kcal.round()} kcal yazıyor ama protein/karbonhidrat/yağdan '
        '${computed.round()} kcal çıkıyor.',
  );
}
