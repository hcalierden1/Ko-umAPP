import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/weight_chart.dart';

/// Runs the twin forward: "where am I heading" plus a what-if scenario.
class TwinScreen extends StatefulWidget {
  final TwinStore store;
  const TwinScreen({super.key, required this.store});

  @override
  State<TwinScreen> createState() => _TwinScreenState();
}

class _TwinScreenState extends State<TwinScreen> {
  double? _intake;
  double? _workout;
  int _horizon = 90;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = store.profile!;
    final scheme = Theme.of(context).colorScheme;
    final cal = store.calibration;
    final today = dayOf(store.now);
    final start = store.currentWeight;

    // Current course: what the logs say the user actually does.
    final loggedIntake = store.avgIntake();
    final baseIntake = loggedIntake ?? store.calorieTarget.toDouble();
    final baseWorkout = store.avgWorkoutKcal();
    final minIntake = Twin.minIntake(p.sex).toDouble();
    final maxIntake = (store.tdeeToday + 1000).toDouble();

    final intake = (_intake ?? baseIntake).clamp(minIntake, maxIntake);
    final workout = (_workout ?? baseWorkout).clamp(0.0, 1200.0);

    List<SimPoint> run(double i, double w, int days) => Twin.simulate(
      profile: p,
      startWeight: start,
      startDay: today,
      dailyIntake: i,
      dailyWorkoutKcal: w,
      calibration: cal?.factor ?? 1.0,
      maxDays: days,
    );

    final course = run(baseIntake, baseWorkout, _horizon);
    final whatIf = run(intake, workout, _horizon);
    final changed =
        (intake - baseIntake).abs() > 1 || (workout - baseWorkout).abs() > 1;
    final courseGoal = Twin.goalDate(run(baseIntake, baseWorkout, 730), p);
    final whatIfGoal = Twin.goalDate(run(intake, workout, 730), p);

    final trend = Twin.trend(store.body)
        .where((t) => !t.day.isBefore(today.subtract(const Duration(days: 60))))
        .toList();

    // First-week pace of the scenario, as % of body weight.
    final weekChange = whatIf[7.clamp(0, whatIf.length - 1)].weight - start;
    final weekPct = -weekChange / start * 100; // loss as positive %
    final gainPct = weekChange / start * 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Koçun')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          SoftCard(
            margin: EdgeInsets.zero,
            color: scheme.primary.withValues(alpha: 0.10),
            child: Text(
              loggedIntake == null
                  ? 'Henüz yemek kaydın yok; koçun kalori hedefine '
                        '(${fmtInt(store.calorieTarget)} kcal) tam uyduğunu varsayıyor. '
                        'Yediklerini kaydettikçe tahmin gerçeğe yaklaşır.'
                  : 'Koçun son 7 günde ortalama ${fmtInt(baseIntake)} kcal '
                        'yediğini ve antrenmanla günde ${fmtInt(baseWorkout)} kcal '
                        'yaktığını biliyor. Böyle devam edersen:',
              style: const TextStyle(height: 1.4),
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 30, label: Text('30 gün')),
                    ButtonSegment(value: 90, label: Text('90 gün')),
                    ButtonSegment(value: 180, label: Text('6 ay')),
                  ],
                  selected: {_horizon},
                  onSelectionChanged: (s) => setState(() => _horizon = s.first),
                ),
                const SizedBox(height: 14),
                WeightChart(
                  trend: [for (final t in trend) ChartPoint(t.day, t.trend)],
                  projection: [
                    for (final s in course) ChartPoint(s.day, s.weight),
                  ],
                  altProjection: changed
                      ? [for (final s in whatIf) ChartPoint(s.day, s.weight)]
                      : const [],
                  goal: p.goalWeightKg,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    _legend(scheme.primary, 'Gidişatın'),
                    if (changed)
                      _legend(
                        Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFD97706),
                        'Senaryo',
                      ),
                    _legend(AppColors.good, 'Hedef'),
                  ],
                ),
                const SizedBox(height: 14),
                _resultRow(
                  'Böyle devam edersen',
                  course.last.weight,
                  courseGoal,
                ),
                if (changed) ...[
                  const Divider(height: 24),
                  _resultRow('Senaryoda', whatIf.last.weight, whatIfGoal),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionTitle('Ya şöyle yaparsam?'),
          SoftCard(
            margin: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Günlük yediğin: ${fmtInt(intake)} kcal',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Slider(
                  value: intake,
                  min: minIntake,
                  max: maxIntake,
                  onChanged: (v) =>
                      setState(() => _intake = (v / 50).round() * 50),
                ),
                Text(
                  'Antrenmanla günlük yakılan: ${fmtInt(workout)} kcal '
                  '(≈ haftada ${fmtNum(workout * 7 / Twin.workoutKcal(WorkoutType.walk, 60, start, intensity: Intensity.vigorous).clamp(1, 9999))} saat tempolu yürüyüş)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Slider(
                  value: workout,
                  min: 0,
                  max: 1200,
                  onChanged: (v) =>
                      setState(() => _workout = (v / 25).round() * 25),
                ),
                if (changed)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _intake = null;
                        _workout = null;
                      }),
                      child: const Text('Sıfırla'),
                    ),
                  ),
                if (weekPct > 1)
                  Text(
                    'Bu senaryo haftada %${fmtNum(weekPct)} kilo kaybı demek. '
                    '%1\'in üstü kas kaybı, safra kesesi taşı ve yorgunluk '
                    'riskini artırır; doktor/diyetisyen eşliğinde yap.',
                    style: const TextStyle(color: AppColors.warn, fontSize: 13),
                  ),
                if (gainPct > 0.5)
                  Text(
                    'Bu senaryo haftada %${fmtNum(gainPct)} kilo artışı demek. '
                    'Haftada %0,25–0,5\'in üstündeki artışın çoğu kas değil '
                    'yağ olur; kas için yeterli protein ve ağırlık antrenmanı şart.',
                    style: const TextStyle(color: AppColors.warn, fontSize: 13),
                  ),
                if (intake <= minIntake + 1)
                  Text(
                    'Doktor gözetimi olmadan günde ${fmtInt(minIntake)} kcal altı '
                    'önerilmez.',
                    style: const TextStyle(color: AppColors.warn, fontSize: 13),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionTitle('Koçun seni ne kadar tanıyor?'),
          SoftCard(
            margin: EdgeInsets.zero,
            child: cal == null
                ? const Text(
                    'Henüz kalibre edilmedi. En az 14 gün boyunca düzenli '
                    'tartılıp günlerin çoğunda yediklerini kaydedersen, koçun '
                    'formüllerle tahmin edilen yakımı senin gerçek '
                    'metabolizmana göre ayarlar.',
                    style: TextStyle(height: 1.4),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatRow(
                        children: [
                          Stat(
                            'Formül tahmini',
                            '${fmtInt(cal.modeledTdee)} kcal',
                          ),
                          Stat(
                            'Gerçek ölçülen',
                            '${fmtInt(cal.observedTdee)} kcal',
                          ),
                          Stat('Düzeltme', '×${fmtNum(cal.factor, digits: 2)}'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Son ${cal.days} günün tartı ve yemek kayıtlarına göre '
                        'günlük yakımın formülden '
                        '${cal.factor >= 1 ? 'yüksek' : 'düşük'} çıkıyor; '
                        'tüm tahminler buna göre düzeltildi. '
                        '(Eksik yemek kaydı yakımı olduğundan yüksek gösterir.)',
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Text(
            'Bu bir tahmin modelidir, tıbbi tavsiye değildir. Su tutma, '
            'hormonlar ve kas kazanımı gerçek sonucu değiştirebilir.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 14, height: 4, color: c),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontSize: 12)),
    ],
  );

  Widget _resultRow(String title, double endWeight, DateTime? goal) {
    final p = widget.store.profile!;
    final reached = p.reached(widget.store.currentWeight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        StatRow(
          children: [
            Stat('$_horizon gün sonra', '${fmtNum(endWeight)} kg'),
            Stat(
              'Hedefe varış',
              reached
                  ? 'Ulaştın!'
                  : goal == null
                  ? '2 yıl içinde yok'
                  : DateFormat('d MMM y').format(goal),
              color: goal != null || reached ? AppColors.good : AppColors.warn,
            ),
          ],
        ),
      ],
    );
  }
}
