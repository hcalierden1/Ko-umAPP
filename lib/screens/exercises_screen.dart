import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/exercises.dart';
import '../data/store.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/weight_chart.dart';

String fmtSet(LiftSet s, bool timed) {
  final w = s.weightKg == 0 ? 'VA' : '${fmtNum(s.weightKg, digits: 2)} kg';
  return '$w × ${s.reps}${timed ? ' sn' : ''}';
}

String _ago(DateTime d, DateTime now) {
  final days = dayOf(now).difference(dayOf(d)).inDays;
  if (days == 0) return 'bugün';
  if (days == 1) return 'dün';
  if (days < 7) return '$days gün önce';
  if (days < 60) return '${days ~/ 7} hafta önce';
  return '${days ~/ 30} ay önce';
}

/// Searchable gym exercise library with the last weight of each exercise.
class ExercisesTab extends StatefulWidget {
  final TwinStore store;

  /// When set, tapping an exercise picks it instead of opening it.
  final ValueChanged<Exercise>? onPick;
  const ExercisesTab({super.key, required this.store, this.onPick});

  @override
  State<ExercisesTab> createState() => _ExercisesTabState();
}

class _ExercisesTabState extends State<ExercisesTab> {
  final _q = TextEditingController();
  Muscle? _muscle;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _open(Exercise e) => widget.onPick != null
      ? widget.onPick!(e)
      : Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ExerciseScreen(store: widget.store, exercise: e),
          ),
        );

  Future<void> _addCustom() async {
    final e = await showDialog<Exercise>(
      context: context,
      builder: (_) =>
          _CustomExerciseDialog(store: widget.store, initial: _q.text),
    );
    if (e != null && mounted) _open(e);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final key = searchKey(_q.text);
    final all = store.exercises.where((e) {
      if (_muscle != null && e.muscle != _muscle) return false;
      if (key.isEmpty) return true;
      final k = searchKey('${e.name} ${e.muscle.label} ${e.equipment.label}');
      return key.split(' ').every(k.contains);
    }).toList();

    // Recently trained exercises (unique, newest first).
    final recentIds = <String>[];
    for (final l in store.lifts) {
      if (!recentIds.contains(l.exerciseId)) recentIds.add(l.exerciseId);
    }
    final showRecent = key.isEmpty && _muscle == null && recentIds.isNotEmpty;
    final recent = [for (final id in recentIds.take(8)) ?store.exercise(id)];

    final byMuscle = <Muscle, List<Exercise>>{};
    for (final e in all) {
      byMuscle.putIfAbsent(e.muscle, () => []).add(e);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Hareket ara (ör. lat pulldown, press)',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _q.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_q.clear),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('Tümü'),
                  selected: _muscle == null,
                  onSelected: (_) => setState(() => _muscle = null),
                ),
              ),
              for (final m in Muscle.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(m.label),
                    selected: _muscle == m,
                    onSelected: (_) =>
                        setState(() => _muscle = _muscle == m ? null : m),
                  ),
                ),
            ],
          ),
        ),
        if (showRecent) ...[
          const SizedBox(height: 12),
          const SectionTitle('Son yaptıkların'),
          for (final e in recent) _tile(e),
        ],
        for (final entry in byMuscle.entries) ...[
          const SizedBox(height: 14),
          SectionTitle(
            entry.key.label,
            trailing: Text(
              '${entry.value.length}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          for (final e in entry.value) _tile(e),
        ],
        if (all.isEmpty)
          const EmptyHint(
            icon: Icons.search_off,
            text: 'Bu isimde hareket yok.',
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _addCustom,
          icon: const Icon(Icons.add),
          label: const Text('Listede yok mu? Kendi hareketini ekle'),
        ),
      ],
    );
  }

  Widget _tile(Exercise e) {
    final last = widget.store.lastLift(e.id);
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    LiftSet? top;
    if (last != null && last.sets.isNotEmpty) {
      top = last.sets.reduce((a, b) => b.weightKg > a.weightKg ? b : a);
    }
    return SoftCard(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: () => _open(e),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${e.equipment.label} · ${e.muscle.label}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          if (top != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fmtSet(top, e.timed),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  _ago(last!.date, widget.store.now),
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            )
          else
            Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }
}

/// Full-screen exercise chooser; returns the chosen exercise.
Future<Exercise?> pickExercise(BuildContext context, TwinStore store) =>
    Navigator.push<Exercise>(
      context,
      MaterialPageRoute(
        builder: (c) => Scaffold(
          appBar: AppBar(title: const Text('Hareket seç')),
          body: ExercisesTab(store: store, onPick: (e) => Navigator.pop(c, e)),
        ),
      ),
    );

/// One exercise: log today's sets (pre-filled from last time), see the
/// history and personal records.
class ExerciseScreen extends StatelessWidget {
  final TwinStore store;
  final Exercise exercise;
  const ExerciseScreen({
    super.key,
    required this.store,
    required this.exercise,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final logs = store.liftsFor(exercise.id);
        final muted = Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: 0.6);
        final last = logs.isEmpty ? null : logs.first;
        final maxW = logs.isEmpty
            ? null
            : logs.map((l) => l.topWeight).reduce((a, b) => a > b ? a : b);
        final best1rm = logs.isEmpty
            ? null
            : logs.map((l) => l.bestOneRepMax).reduce((a, b) => a > b ? a : b);
        final today = logs.where((l) => sameDay(l.date, store.now)).firstOrNull;
        final chart = [
          for (final l in logs.reversed) ChartPoint(dayOf(l.date), l.topWeight),
        ];

        return Scaffold(
          appBar: AppBar(title: Text(exercise.name)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showLiftSheet(
              context,
              store,
              exercise,
              existing: today,
              template: last,
            ),
            icon: Icon(today == null ? Icons.add : Icons.edit),
            label: Text(today == null ? 'Bugünü kaydet' : 'Bugünü düzenle'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            children: [
              Text(
                '${exercise.equipment.label} · ${exercise.muscle.label}',
                style: TextStyle(color: muted),
              ),
              SoftCard(
                child: StatRow(
                  children: [
                    Stat(
                      'Son',
                      last == null || last.sets.isEmpty
                          ? '—'
                          : fmtSet(
                              last.sets.reduce(
                                (a, b) => b.weightKg > a.weightKg ? b : a,
                              ),
                              exercise.timed,
                            ),
                    ),
                    Stat(
                      'En yüksek',
                      maxW == null ? '—' : '${fmtNum(maxW, digits: 2)} kg',
                      color: AppColors.good,
                    ),
                    if (!exercise.timed)
                      Stat(
                        'Tahmini 1RM',
                        best1rm == null || best1rm == 0
                            ? '—'
                            : '${fmtNum(best1rm)} kg',
                      ),
                  ],
                ),
              ),
              if (!exercise.timed && best1rm != null && best1rm > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    '1RM: tek tekrarda kaldırabileceğin tahmini ağırlık '
                    '(Epley: ağırlık × (1 + tekrar/30)).',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
              if (chart.length >= 2) ...[
                const SizedBox(height: 14),
                const SectionTitle('En ağır set'),
                SoftCard(
                  margin: EdgeInsets.zero,
                  child: WeightChart(height: 160, raw: chart, trend: chart),
                ),
              ],
              const SizedBox(height: 14),
              SectionTitle('Geçmiş', trailing: Text('${logs.length} seans')),
              if (logs.isEmpty)
                const EmptyHint(
                  icon: Icons.history,
                  text: 'Henüz kayıt yok.\n"Bugünü kaydet" ile setlerini gir.',
                ),
              for (final l in logs)
                SoftCard(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  onTap: () =>
                      showLiftSheet(context, store, exercise, existing: l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              dayLabel(l.date, store.now),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!exercise.timed)
                            Text(
                              'Hacim ${fmtInt(l.volume)} kg',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final s in l.sets)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(fmtSet(s, exercise.timed)),
                            ),
                        ],
                      ),
                      if (l.note.isNotEmpty)
                        Text(
                          l.note,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showLiftSheet(
  BuildContext context,
  TwinStore store,
  Exercise ex, {
  LiftLog? existing,
  LiftLog? template,
  DateTime? date,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _LiftSheet(
    store: store,
    exercise: ex,
    existing: existing,
    template: template,
    date: date,
  ),
);

class _LiftSheet extends StatefulWidget {
  final TwinStore store;
  final Exercise exercise;
  final LiftLog? existing;
  final LiftLog? template;

  /// Day a new log is recorded on (defaults to now).
  final DateTime? date;
  const _LiftSheet({
    required this.store,
    required this.exercise,
    this.existing,
    this.template,
    this.date,
  });

  @override
  State<_LiftSheet> createState() => _LiftSheetState();
}

class _LiftSheetState extends State<_LiftSheet> {
  final _form = GlobalKey<FormState>();
  final _rows = <(TextEditingController, TextEditingController)>[];
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    final src = widget.existing ?? widget.template;
    final sets =
        src?.sets ?? const [LiftSet(0, 10), LiftSet(0, 10), LiftSet(0, 10)];
    for (final s in sets) {
      _addRow(s);
    }
    _note = TextEditingController(text: widget.existing?.note ?? '');
  }

  void _addRow([LiftSet? s]) {
    final last = _rows.isEmpty ? null : _rows.last;
    _rows.add((
      TextEditingController(
        text: s != null
            ? (s.weightKg == 0 ? '' : fmtNum(s.weightKg, digits: 2))
            : last?.$1.text ?? '',
      ),
      TextEditingController(
        text: s != null ? '${s.reps}' : last?.$2.text ?? '10',
      ),
    ));
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.$1.dispose();
      r.$2.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = widget.store;
    final sets = [
      for (final r in _rows)
        LiftSet(parseNum(r.$1.text) ?? 0, int.parse(r.$2.text)),
    ];
    await store.upsertLift(
      LiftLog(
        id: widget.existing?.id ?? store.newId(),
        date: widget.existing?.date ?? widget.date ?? store.now,
        exerciseId: widget.exercise.id,
        sets: sets,
        note: _note.text.trim(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ex.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                DateFormat('d MMMM EEEE').format(
                  widget.existing?.date ?? widget.date ?? widget.store.now,
                ),
                style: TextStyle(fontSize: 13, color: muted),
              ),
              if (widget.existing == null && widget.template != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Geçen seferki setlerin dolduruldu (${_ago(widget.template!.date, widget.store.now)}). '
                    'Bu sefer ne yaptıysan onu yaz.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
              const SizedBox(height: 12),
              for (final (i, r) in _rows.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        child: Text(
                          '${i + 1}.',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Expanded(
                        child: TextFormField(
                          controller: r.$1,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Ağırlık',
                            suffixText: 'kg',
                            hintText: ex.equipment == Equipment.bodyweight
                                ? 'VA'
                                : null,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return null; // 0 = VA
                            }
                            final n = parseNum(v);
                            return (n == null || n < 0 || n > 600)
                                ? '0–600'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: r.$2,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: ex.timed ? 'Süre' : 'Tekrar',
                            suffixText: ex.timed ? 'sn' : null,
                          ),
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            return (n == null ||
                                    n < 1 ||
                                    n > (ex.timed ? 3600 : 200))
                                ? 'Geçersiz'
                                : null;
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: 'Seti sil',
                        onPressed: _rows.length == 1
                            ? null
                            : () => setState(() {
                                final removed = _rows.removeAt(i);
                                removed.$1.dispose();
                                removed.$2.dispose();
                              }),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(_addRow),
                  icon: const Icon(Icons.add),
                  label: const Text('Set ekle'),
                ),
              ),
              Text(
                'Ağırlığı boş bırakırsan vücut ağırlığı (VA) sayılır. Makinede '
                'plaka/kademe numarası değil, yazan kg değerini gir.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Not (ör. koltuk 4, son set zorladı)',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (widget.existing != null)
                    IconButton(
                      onPressed: () async {
                        if (await confirmDelete(context, 'Kayıt')) {
                          await widget.store.deleteLift(widget.existing!.id);
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('Kaydet'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomExerciseDialog extends StatefulWidget {
  final TwinStore store;
  final String initial;
  const _CustomExerciseDialog({required this.store, required this.initial});

  @override
  State<_CustomExerciseDialog> createState() => _CustomExerciseDialogState();
}

class _CustomExerciseDialogState extends State<_CustomExerciseDialog> {
  late final _name = TextEditingController(text: widget.initial);
  Muscle _muscle = Muscle.chest;
  Equipment _equipment = Equipment.machine;
  bool _timed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni hareket'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Hareketin adı'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Muscle>(
              initialValue: _muscle,
              decoration: const InputDecoration(labelText: 'Kas grubu'),
              items: [
                for (final m in Muscle.values)
                  DropdownMenuItem(value: m, child: Text(m.label)),
              ],
              onChanged: (v) => setState(() => _muscle = v!),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Equipment>(
              initialValue: _equipment,
              decoration: const InputDecoration(labelText: 'Ekipman'),
              items: [
                for (final e in Equipment.values)
                  DropdownMenuItem(value: e, child: Text(e.label)),
              ],
              onChanged: (v) => setState(() => _equipment = v!),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Süreyle yapılıyor (sn)'),
              value: _timed,
              onChanged: (v) => setState(() => _timed = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () async {
            if (_name.text.trim().isEmpty) return;
            final e = await widget.store.addCustomExercise(
              _name.text,
              _muscle,
              _equipment,
              timed: _timed,
            );
            if (context.mounted) Navigator.pop(context, e);
          },
          child: const Text('Ekle'),
        ),
      ],
    );
  }
}
