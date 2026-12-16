import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme.dart';
import 'exercises_screen.dart';

const weekdayNames = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

/// Haftalık spor programı: the seven weekdays, each with the moves done on
/// that day. Set once; it stays the same every week until the user edits it.
class SportCalendar extends StatelessWidget {
  final TwinStore store;
  const SportCalendar({super.key, required this.store});

  Future<void> _add(BuildContext context, int weekday) async {
    final ex = await pickExercise(context, store);
    if (ex == null) return;
    await store.addToPlan(weekday, ex.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final muted = Theme.of(
        context,
      ).colorScheme.onSurface.withValues(alpha: 0.6);
      final today = store.now.weekday;
      final trainDays = [
        for (var d = 1; d <= 7; d++)
          if (store.planFor(d).isNotEmpty) d,
      ].length;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const Text(
            'Haftalık programın',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            trainDays == 0
                ? 'Her günün altına o gün yaptığın hareketleri ekle. '
                      'Program her hafta aynı kalır.'
                : 'Haftada $trainDays gün spor · her hafta aynı kalır, '
                      'istediğinde değiştir.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          for (var d = 1; d <= 7; d++)
            _DayCard(
              store: store,
              weekday: d,
              isToday: d == today,
              onAdd: () => _add(context, d),
            ),
        ],
      );
    },
  );
}

class _DayCard extends StatelessWidget {
  final TwinStore store;
  final int weekday;
  final bool isToday;
  final VoidCallback onAdd;
  const _DayCard({
    required this.store,
    required this.weekday,
    required this.isToday,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final ids = store.planFor(weekday);

    return SoftCard(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 6),
      color: isToday ? scheme.primary.withValues(alpha: 0.08) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: weekdayNames[weekday - 1],
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isToday ? scheme.primary : null,
                        ),
                      ),
                      if (isToday)
                        TextSpan(
                          text: '  Bugün',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Hareket'),
              ),
            ],
          ),
          if (ids.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Dinlenme günü',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
            ),
          for (final id in ids) _row(context, id),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String id) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final ex = store.exercise(id);
    final last = store.lastLift(id);
    final now = store.now;
    LiftLog? doneToday;
    if (isToday) {
      for (final l in store.lifts) {
        if (l.exerciseId == id && sameDay(l.date, now)) {
          doneToday = l;
          break;
        }
      }
    }
    final timed = ex?.timed ?? false;
    final info = last == null
        ? (isToday ? 'Yaptığında dokun, setlerini kaydet' : 'Henüz kayıt yok')
        : '${doneToday != null ? 'Bugün' : 'Son'}: '
              '${last.sets.map((s) => fmtSet(s, timed)).join(', ')}';

    return InkWell(
      onTap: ex == null || !isToday
          ? null
          : () => doneToday != null
                ? showLiftSheet(context, store, ex, existing: doneToday)
                : showLiftSheet(context, store, ex, template: last),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(
              doneToday != null ? Icons.check_circle : Icons.fitness_center,
              size: 18,
              color: doneToday != null ? AppColors.good : scheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ex?.name ?? 'Silinmiş hareket',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    info,
                    style: TextStyle(fontSize: 12, color: muted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Programdan çıkar',
              visualDensity: VisualDensity.compact,
              onPressed: () => store.removeFromPlan(weekday, id),
              icon: Icon(Icons.close, size: 18, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
