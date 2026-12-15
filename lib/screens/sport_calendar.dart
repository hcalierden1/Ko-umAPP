import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'exercises_screen.dart';
import 'workout_screen.dart' show showWorkoutSheet;

/// Monday of the week [d] falls in.
DateTime weekStart(DateTime d) =>
    dayOf(d).subtract(Duration(days: d.weekday - DateTime.monday));

/// Spor takvimi: one week, Monday to Sunday, with the moves and sessions
/// done on each day. Tap a day's button to add a move to that day.
class SportCalendar extends StatefulWidget {
  final TwinStore store;
  const SportCalendar({super.key, required this.store});

  @override
  State<SportCalendar> createState() => _SportCalendarState();
}

class _SportCalendarState extends State<SportCalendar> {
  /// Weeks away from the current one (0 = this week, -1 = last week).
  int _offset = 0;

  /// A past day gets a midday time; today keeps the real time.
  DateTime _stamp(DateTime day) {
    final now = widget.store.now;
    return sameDay(day, now) ? now : DateTime(day.year, day.month, day.day, 12);
  }

  Future<void> _addMove(DateTime day) async {
    final ex = await pickExercise(context, widget.store);
    if (ex == null || !mounted) return;
    await showLiftSheet(
      context,
      widget.store,
      ex,
      template: widget.store.lastLift(ex.id),
      date: _stamp(day),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final today = dayOf(store.now);
    final start = weekStart(today).add(Duration(days: 7 * _offset));
    final days = [for (var i = 0; i < 7; i++) start.add(Duration(days: i))];
    final end = days.last;
    final fmt = DateFormat('d MMM');

    var activeDays = 0, moves = 0;
    for (final d in days) {
      final l = store.lifts.where((x) => sameDay(x.date, d)).length;
      final w = store.workouts.where((x) => sameDay(x.date, d)).length;
      moves += l;
      if (l + w > 0) activeDays++;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Önceki hafta',
              onPressed: () => setState(() => _offset--),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    _offset == 0
                        ? 'Bu hafta'
                        : _offset == -1
                        ? 'Geçen hafta'
                        : '${fmt.format(start)} – ${fmt.format(end)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _offset >= -1
                        ? '${fmt.format(start)} – ${fmt.format(end)}'
                        : '$activeDays gün spor · $moves hareket',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Sonraki hafta',
              onPressed: _offset >= 0 ? null : () => setState(() => _offset++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (_offset >= -1)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '$activeDays gün spor · $moves hareket',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
          ),
        for (final d in days)
          _DayCard(
            store: store,
            day: d,
            isToday: d == today,
            isFuture: d.isAfter(today),
            onAdd: () => _addMove(d),
            onAddSession: () =>
                showWorkoutSheet(context, store, date: _stamp(d)),
          ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final TwinStore store;
  final DateTime day;
  final bool isToday, isFuture;
  final VoidCallback onAdd, onAddSession;
  const _DayCard({
    required this.store,
    required this.day,
    required this.isToday,
    required this.isFuture,
    required this.onAdd,
    required this.onAddSession,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final lifts = store.lifts.where((l) => sameDay(l.date, day)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final sessions = store.workouts.where((w) => sameDay(w.date, day)).toList();
    final empty = lifts.isEmpty && sessions.isEmpty;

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
                        text: DateFormat('EEEE').format(day),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isToday ? scheme.primary : null,
                        ),
                      ),
                      TextSpan(
                        text:
                            '  ${isToday ? 'Bugün' : DateFormat('d MMM').format(day)}',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isFuture) ...[
                IconButton(
                  tooltip: 'Kardiyo / seans ekle',
                  visualDensity: VisualDensity.compact,
                  onPressed: onAddSession,
                  icon: const Icon(Icons.directions_run, size: 20),
                ),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Hareket'),
                ),
              ],
            ],
          ),
          if (empty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                isFuture ? '—' : 'Spor yok',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
            ),
          for (final l in lifts) _liftRow(context, l),
          for (final w in sessions)
            InkWell(
              onTap: () => showWorkoutSheet(context, store, existing: w),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(workoutIcon(w.type), size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        w.type.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '${w.minutes} dk · ${fmtInt(w.kcal)} kcal',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _liftRow(BuildContext context, LiftLog l) {
    final ex = store.exercise(l.exerciseId);
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final timed = ex?.timed ?? false;
    return InkWell(
      onTap: ex == null
          ? null
          : () => showLiftSheet(context, store, ex, existing: l),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.fitness_center,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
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
                    [
                      '${l.sets.length} set',
                      l.sets.map((s) => fmtSet(s, timed)).join(', '),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: muted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
