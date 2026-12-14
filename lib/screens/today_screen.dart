import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/weight_chart.dart';
import 'body_screen.dart';
import 'energy_screen.dart';
import 'food_screen.dart';
import 'profile_screen.dart';
import 'workout_screen.dart';

/// Daily dashboard: the twin's state at a glance plus quick actions.
class TodayScreen extends StatelessWidget {
  final TwinStore store;
  final VoidCallback openTwin;
  const TodayScreen({super.key, required this.store, required this.openTwin});

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final scheme = Theme.of(context).colorScheme;
    final now = store.now;
    final w = store.currentWeight;
    final total = (p.goalWeightKg - p.startWeightKg).abs();
    final done = p.progressKg(w);
    final progress = total <= 0 ? 1.0 : (done / total).clamp(0.0, 1.0);
    final bmi = Twin.bmi(w, p.heightCm);
    final eaten = store.intakeOn(now);
    final burned = store.burnedOn(now);
    final left = store.calorieTarget + burned - eaten;
    final weighedToday =
        store.body.isNotEmpty && sameDay(store.body.first.date, now);
    final rate = Twin.weeklyRate(store.body, now);

    // Quick look ahead with the current plan.
    final sim = Twin.simulate(
      profile: p,
      startWeight: w,
      startDay: dayOf(now),
      dailyIntake: store.avgIntake() ?? store.calorieTarget.toDouble(),
      dailyWorkoutKcal: store.avgWorkoutKcal(),
      calibration: store.calibration?.factor ?? 1.0,
      maxDays: 730,
      stopAtGoal: true,
    );
    final goalDate = Twin.goalDate(sim, p);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('d MMMM EEEE').format(now),
                        style: TextStyle(
                          color: scheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                      Text(
                        'Merhaba ${p.name.split(' ').first}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                SoftIconButton(
                  icon: Icons.person_outline,
                  tooltip: 'Profil',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(store: store),
                    ),
                  ),
                ),
              ],
            ),
            // Progress toward the goal weight.
            SoftCard(
              margin: const EdgeInsets.only(top: 16),
              onTap: openTwin,
              child: Row(
                children: [
                  ProgressRing(
                    value: progress,
                    size: 92,
                    center: Text(
                      '%${(progress * 100).round()}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${fmtNum(w)} kg',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          // done > 0 is progress; show the real direction.
                          done < -0.05
                              ? '${p.gaining ? '−' : '+'}${fmtNum(-done)} kg'
                              : '${done < 0.05 ? '' : '${p.gaining ? '+' : '−'}${fmtNum(done)} kg · '}'
                                    '${fmtNum((p.goalWeightKg - w).abs() * (p.reached(w) ? 0 : 1))} kg kaldı',
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          goalDate == null
                              ? 'Bu gidişle hedef 2 yıldan uzak'
                              : p.reached(w)
                              ? 'Hedefe ulaştın!'
                              : 'Tahmini hedef: ${DateFormat('d MMMM y').format(goalDate)}',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SoftCard(
              onTap: openTwin,
              child: StatRow(
                children: [
                  Stat('VKİ', '${fmtNum(bmi)} · ${Twin.bmiLabel(bmi)}'),
                  Stat(
                    'Haftalık',
                    rate == null
                        ? '—'
                        : '${rate > 0 ? '+' : ''}${fmtNum(rate, digits: 2)} kg',
                    color: rate == null
                        ? null
                        : (p.gaining ? rate >= 0 : rate <= 0)
                        ? AppColors.good
                        : AppColors.warn,
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionTitle(
              'Bugün',
              trailing: TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => EnergyScreen(store: store)),
                ),
                icon: const Icon(Icons.info_outline, size: 18),
                label: const Text('Nasıl hesaplanıyor?'),
              ),
            ),
            SoftCard(
              margin: EdgeInsets.zero,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => EnergyScreen(store: store)),
              ),
              child: Column(
                children: [
                  StatRow(
                    children: [
                      Stat('Hedef', fmtInt(store.calorieTarget)),
                      Stat('Yenen', fmtInt(eaten)),
                      Stat('Yakılan', fmtInt(burned), color: AppColors.good),
                      Stat(
                        left < 0 ? 'Fazla' : 'Kalan',
                        fmtInt(left.abs()),
                        color: left < 0 ? AppColors.warn : scheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      value: (eaten / (store.calorieTarget + burned)).clamp(
                        0,
                        1,
                      ),
                      color: left < 0 ? AppColors.warn : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Action(
                    icon: Icons.monitor_weight_outlined,
                    label: weighedToday ? 'Tartıldın ✓' : 'Tartıl',
                    onTap: () => showBodySheet(context, store),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Action(
                    icon: Icons.restaurant_outlined,
                    label: 'Yemek',
                    onTap: () => showFoodSheet(context, store),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Action(
                    icon: Icons.fitness_center,
                    label: 'Antrenman',
                    onTap: () => showWorkoutSheet(context, store),
                  ),
                ),
              ],
            ),
            if (store.body.length >= 2) ...[
              const SizedBox(height: 16),
              const SectionTitle('Son 30 gün'),
              SoftCard(
                margin: EdgeInsets.zero,
                child: Builder(
                  builder: (_) {
                    final from = dayOf(now).subtract(const Duration(days: 30));
                    final t = Twin.trend(
                      store.body,
                    ).where((e) => !e.day.isBefore(from)).toList();
                    return WeightChart(
                      height: 160,
                      raw: [for (final e in t) ChartPoint(e.day, e.weight)],
                      trend: [for (final e in t) ChartPoint(e.day, e.trend)],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Action({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => SoftCard(
    margin: EdgeInsets.zero,
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    onTap: onTap,
    child: Column(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
