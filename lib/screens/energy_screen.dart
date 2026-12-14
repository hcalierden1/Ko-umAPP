import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shows, with the user's own numbers, how the daily calorie need is
/// calculated and which scientific sources each step relies on.
class EnergyScreen extends StatelessWidget {
  final TwinStore store;
  const EnergyScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final now = store.now;
    final w = store.currentWeight;
    final age = p.ageOn(now);
    final bmr = Twin.bmr(
      sex: p.sex,
      weightKg: w,
      heightCm: p.heightCm,
      age: age,
    );
    final fat = store.bodyFat;
    final katch = fat == null
        ? null
        : Twin.katchMcArdle(weightKg: w, bodyFatPct: fat.pct);
    final formulaTdee = bmr * p.activity.factor;
    final cal = store.calibration;
    final tdee = store.tdeeToday;
    final raw = tdee + p.intakeOffset;
    final floor = Twin.minIntake(p.sex);
    final target = store.calorieTarget;
    final bmi = Twin.bmi(w, p.heightCm);
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.65);
    final male = p.sex == Sex.male;

    return Scaffold(
      appBar: AppBar(title: const Text('Kalori ihtiyacın')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          SoftCard(
            margin: EdgeInsets.zero,
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.10),
            child: Row(
              children: [
                Expanded(child: Stat('Günlük ihtiyaç', '${fmtInt(tdee)} kcal')),
                Expanded(
                  child: Stat(
                    p.gaining ? 'Kilo alma hedefi' : 'Kilo verme hedefi',
                    '${fmtInt(target)} kcal',
                    color: AppColors.good,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Girdiler: ${male ? 'Erkek' : 'Kadın'}, $age yaş, '
            '${fmtNum(p.heightCm)} cm, ${fmtNum(w)} kg (trend), '
            '${p.activity.label.toLowerCase()}.',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          _Step(
            n: 1,
            title: 'Bazal metabolizma (BMR)',
            value: '${fmtInt(bmr)} kcal',
            body:
                'Hiç kıpırdamasan vücudunun bir günde yaktığı enerji. '
                'Mifflin–St Jeor denklemiyle:\n'
                '10 × ${fmtNum(w)} + 6,25 × ${fmtNum(p.heightCm)} − 5 × $age '
                '${male ? '+ 5' : '− 161'} = ${fmtInt(bmr)} kcal\n'
                'Sağlıklı ve obez yetişkinlerde en isabetli denklem olarak '
                'bulunmuştur (gerçek değere ±%10 içinde en sık isabet). [1][2]',
            muted: muted,
          ),
          if (katch != null)
            _Step(
              n: 0,
              title: 'İkinci görüş: Katch–McArdle',
              value: '${fmtInt(katch)} kcal',
              body:
                  'Yağsız kütleden hesaplar; yağ oranı biliniyorsa '
                  'kaslı kişilerde daha isabetli olabilir.\n'
                  'Yağ oranı %${fmtNum(fat!.pct)} '
                  '(${fat.measured ? 'girdiğin değer' : 'boyun/bel${male ? '' : '/kalça'} ölçülerinden ABD Donanması yöntemiyle tahmin [4]'}) → '
                  'yağsız kütle ${fmtNum(w * (1 - fat.pct / 100))} kg\n'
                  '370 + 21,6 × ${fmtNum(w * (1 - fat.pct / 100))} = ${fmtInt(katch)} kcal [3]\n'
                  'Fark ${fmtInt((katch - bmr).abs())} kcal. Hesapta Mifflin–St Jeor '
                  'kullanılır; asıl düzeltmeyi senin tartı verilerin yapar (4. adım).',
              muted: muted,
            ),
          _Step(
            n: 2,
            title: 'Günlük hareket katsayısı',
            value: '× ${fmtNum(p.activity.factor, digits: 3)}',
            body:
                '"${p.activity.label}" için BMR × ${fmtNum(p.activity.factor, digits: 3)} '
                '= ${fmtInt(formulaTdee)} kcal. Bu katsayı sporu içermez; '
                'antrenmanlar ayrıca, yapıldığı gün eklenir. Böylece aynı enerji '
                'iki kez sayılmaz. Katsayılar Harris–Benedict ile kullanılan '
                'klasik değerlerin spor hariç kısmıdır.',
            muted: muted,
          ),
          _Step(
            n: 3,
            title: 'Spor',
            value: 'gün gün eklenir',
            body:
                'Nabız girersen: Keytel denklemi [11] — nabız, yaş, kilo ve '
                'cinsiyetle kişiye özel; tipik sapma ±%10–15.\n'
                'Nabız yoksa: (MET − 1) × kilo × saat. MET değerleri seçtiğin '
                'şiddete (hafif/orta/yoğun) göre Fiziksel Aktiviteler '
                'Kompendiyumu\'ndan [5]; ortalama kişiyi varsaydığı için '
                '±%20–30 sapabilir. "−1", dinlenme yakımı 1. adımda zaten '
                'sayıldığı için çıkarılır.\n'
                'Örnek: 30 dk orta tempo koşu (MET ${fmtNum(WorkoutType.run.met(Intensity.moderate))}) → '
                '${fmtNum(WorkoutType.run.met(Intensity.moderate) - 1)} × ${fmtNum(w)} × 0,5 = '
                '${fmtInt(Twin.workoutKcal(WorkoutType.run, 30, w))} kcal',
            muted: muted,
          ),
          _Step(
            n: 4,
            title: 'Senin verinle düzeltme',
            value: cal == null
                ? 'henüz yok'
                : '× ${fmtNum(cal.factor, digits: 2)}',
            body: cal == null
                ? 'Denklemler ortalama bir insanı tahmin eder; kişiden kişiye '
                      '±%10–15 sapabilir. 14+ gün tartılıp yediklerini '
                      'kaydedince koçun gerçek yakımını hesaplar: '
                      'yenen ortalama + (kaybedilen kilo × 7700) ÷ gün.'
                : 'Son ${cal.days} günde gerçek yakımın ${fmtInt(cal.observedTdee)} kcal, '
                      'formülün tahmini ${fmtInt(cal.modeledTdee)} kcal çıktı. '
                      'Günlük ihtiyaç bu oranla düzeltildi (±%20 ile sınırlı).',
            muted: muted,
          ),
          _Step(
            n: 5,
            title: p.gaining ? 'Kilo alma hedefi' : 'Kilo verme hedefi',
            value: '${fmtInt(target)} kcal',
            body: p.gaining
                ? '${fmtInt(tdee)} + ${p.plannedDeficit} (planladığın fazla) = '
                      '${fmtInt(raw)} kcal.\n'
                      'Kas ağırlıklı kilo almak için günde 250–500 kcal fazla ve '
                      'haftada vücut ağırlığının %0,25–0,5\'i kadar artış önerilir; '
                      'daha hızlısı çoğunlukla yağ olarak birikir. Kilogram başına '
                      'günde 1,6–2,2 g protein ve düzenli ağırlık antrenmanı gerekir.\n'
                      'Kilo arttıkça yakım da artar; koçun bunu her gün yeniden '
                      'hesaplar, bu yüzden ilerleme zamanla yavaşlar — bu normaldir.'
                : '${fmtInt(tdee)} − ${p.plannedDeficit} (planladığın açık) = '
                      '${fmtInt(raw)} kcal'
                      '${raw < floor ? ' → güvenli taban olan ${fmtInt(floor)} kcal\'ye yükseltildi' : ''}.\n'
                      'Doktor gözetimi olmadan ${male ? 'erkeklerde 1500' : 'kadınlarda 1200'} '
                      'kcal altı önerilmez; haftada 0,5–1 kg kayıp hedeflenir. [6]\n'
                      '1 kg yağ ≈ 7700 kcal [7]. Kilo azaldıkça yakım da azalır; '
                      'koçun bunu her gün yeniden hesaplar [8], bu yüzden ilerleme '
                      'zamanla yavaşlar — bu normaldir.',
            muted: muted,
          ),
          _Step(
            n: 6,
            title: 'Vücut kitle indeksi',
            value: '${fmtNum(bmi)} · ${Twin.bmiLabel(bmi)}',
            body:
                '${fmtNum(w)} ÷ (${fmtNum(p.heightCm / 100, digits: 2)})² . '
                'DSÖ sınıflaması [9]. Kaslı kişilerde yanıltıcı olabilir; '
                'bel çevresi ve yağ oranıyla birlikte değerlendir.',
            muted: muted,
          ),
          const SizedBox(height: 18),
          const SectionTitle('Kaynaklar'),
          for (final (i, s) in _sources.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '[${i + 1}] $s',
                style: TextStyle(fontSize: 12, color: muted, height: 1.35),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Bu hesaplar sağlıklı yetişkinler için tahmindir; tıbbi tavsiye '
            'değildir. Hamilelik, emzirme, kronik hastalık veya ilaç '
            'kullanımında doktoruna/diyetisyenine danış.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}

const _sources = [
  'Mifflin MD, St Jeor ST, Hill LA, Scott BJ, Daugherty SA, Koh YO. A new '
      'predictive equation for resting energy expenditure in healthy '
      'individuals. Am J Clin Nutr. 1990;51(2):241–247.',
  'Frankenfield D, Roth-Yousey L, Compher C. Comparison of predictive '
      'equations for resting metabolic rate in healthy nonobese and obese '
      'adults: a systematic review. J Am Diet Assoc. 2005;105(5):775–789.',
  'McArdle WD, Katch FI, Katch VL. Exercise Physiology: Nutrition, Energy, '
      'and Human Performance. Lippincott Williams & Wilkins.',
  'Hodgdon JA, Beckett MB. Prediction of percent body fat for U.S. Navy men '
      'and women from body circumferences and height. Naval Health Research '
      'Center, 1984 (Rapor 84-11 ve 84-29).',
  'Ainsworth BE, Haskell WL, Herrmann SD, et al. 2011 Compendium of '
      'Physical Activities: a second update of codes and MET values. Med Sci '
      'Sports Exerc. 2011;43(8):1575–1581.',
  'NHLBI. Clinical Guidelines on the Identification, Evaluation, and '
      'Treatment of Overweight and Obesity in Adults. NIH, 1998.',
  'Wishnofsky M. Caloric equivalents of gained or lost weight. Am J Clin '
      'Nutr. 1958;6(5):542–546.',
  'Hall KD, Sacks G, Chandramohan D, et al. Quantification of the effect '
      'of energy imbalance on bodyweight. Lancet. 2011;378(9793):826–837.',
  'Dünya Sağlık Örgütü (WHO). Obesity: preventing and managing the global '
      'epidemic. WHO Technical Report Series 894, 2000.',
  'WHO guidelines on physical activity and sedentary behaviour, 2020 '
      '(haftada en az 150 dk orta şiddetli aktivite).',
  'Keytel LR, Goedecke JH, Noakes TD, et al. Prediction of energy '
      'expenditure from heart rate monitoring during submaximal exercise. '
      'J Sports Sci. 2005;23(3):289–297.',
];

class _Step extends StatelessWidget {
  final int n;
  final String title, value, body;
  final Color muted;
  const _Step({
    required this.n,
    required this.title,
    required this.value,
    required this.body,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: scheme.primary.withValues(
                  alpha: n == 0 ? 0.08 : 0.18,
                ),
                child: n == 0
                    ? Icon(
                        Icons.compare_arrows,
                        size: 15,
                        color: scheme.primary,
                      )
                    : Text(
                        '$n',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(fontSize: 13, height: 1.45, color: muted),
          ),
        ],
      ),
    );
  }
}
