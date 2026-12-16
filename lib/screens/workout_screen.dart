import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'body_screen.dart' show DateRow;
import 'exercises_screen.dart';
import 'sport_calendar.dart';

/// Spor tab: calorie-burning sessions and the gym exercise log.
class WorkoutScreen extends StatelessWidget {
  final TwinStore store;
  const WorkoutScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Spor'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Program'),
              Tab(text: 'Seanslar'),
              Tab(text: 'Hareketler'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            SportCalendar(store: store),
            _Sessions(store: store),
            ExercisesTab(store: store),
          ],
        ),
      ),
    );
  }
}

class _Sessions extends StatelessWidget {
  final TwinStore store;
  const _Sessions({required this.store});

  @override
  Widget build(BuildContext context) {
    final weekMin = store.workoutMinutesThisWeek();
    final groups = <DateTime, List<Workout>>{};
    for (final w in store.workouts) {
      groups.putIfAbsent(dayOf(w.date), () => []).add(w);
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'session',
        onPressed: () => showWorkoutSheet(context, store),
        icon: const Icon(Icons.add),
        label: const Text('Seans ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatRow(
                  children: [
                    Stat('Bu hafta', '$weekMin dk'),
                    Stat(
                      'Bugün yakılan',
                      '${fmtInt(store.burnedOn(store.now))} kcal',
                    ),
                    Stat(
                      'Ort./gün (14g)',
                      '${fmtInt(store.avgWorkoutKcal())} kcal',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (weekMin / 150).clamp(0, 1),
                    minHeight: 10,
                    color: weekMin >= 150 ? AppColors.good : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  weekMin >= 150
                      ? 'Haftalık 150 dk hedefini tamamladın!'
                      : 'DSÖ önerisi: haftada en az 150 dk orta tempo (${150 - weekMin} dk kaldı)',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          if (store.workouts.isEmpty)
            const EmptyHint(
              icon: Icons.fitness_center,
              text:
                  'Henüz seans yok.\nYaptığın sporu ekle, koçun yakılan kaloriyi hesaba katsın.',
            ),
          for (final entry in groups.entries) ...[
            const SizedBox(height: 14),
            SectionTitle(
              dayLabel(entry.key, store.now),
              trailing: Text(
                '${fmtInt(entry.value.fold(0, (s, w) => s + w.kcal))} kcal',
              ),
            ),
            for (final w in entry.value)
              SoftCard(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                onTap: () => showWorkoutSheet(context, store, existing: w),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.12),
                      child: Icon(
                        workoutIcon(w.type),
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.type.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            [
                              '${w.minutes} dk',
                              w.intensity.label.toLowerCase(),
                              if (w.avgHr != null) '♥ ${w.avgHr}',
                              if (w.note.isNotEmpty) w.note,
                            ].join(' · '),
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${fmtInt(w.kcal)} kcal',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

Future<void> showWorkoutSheet(
  BuildContext context,
  TwinStore store, {
  Workout? existing,
  DateTime? date,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _WorkoutSheet(store: store, existing: existing, date: date),
);

class _WorkoutSheet extends StatefulWidget {
  final TwinStore store;
  final Workout? existing;
  final DateTime? date;
  const _WorkoutSheet({required this.store, this.existing, this.date});

  @override
  State<_WorkoutSheet> createState() => _WorkoutSheetState();
}

enum _Method { met, heartRate, manual }

class _WorkoutSheetState extends State<_WorkoutSheet> {
  final _form = GlobalKey<FormState>();
  late WorkoutType _type;
  late Intensity _intensity;
  late DateTime _date;
  late final TextEditingController _min, _kcal, _note, _hr;
  bool _kcalEdited = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? WorkoutType.walk;
    _intensity = e?.intensity ?? Intensity.moderate;
    _date = e?.date ?? widget.date ?? widget.store.now;
    _min = TextEditingController(text: '${e?.minutes ?? 30}');
    _hr = TextEditingController(text: e?.avgHr == null ? '' : '${e!.avgHr}');
    _note = TextEditingController(text: e?.note ?? '');
    _kcal = TextEditingController(text: e == null ? '' : '${e.kcal}');
    _kcalEdited = e != null && e.kcal != _estimate().$1;
    if (e == null) _kcal.text = '${_estimate().$1}';
  }

  @override
  void dispose() {
    for (final c in [_min, _kcal, _note, _hr]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Best available estimate and the method used.
  (int, _Method) _estimate() {
    final store = widget.store;
    final p = store.profile!;
    final m = int.tryParse(_min.text) ?? 0;
    final hr = int.tryParse(_hr.text);
    if (hr != null) {
      final v = Twin.heartRateKcal(
        sex: p.sex,
        age: p.ageOn(store.now),
        weightKg: store.currentWeight,
        heightCm: p.heightCm,
        avgHr: hr,
        minutes: m,
      );
      if (v != null) return (v, _Method.heartRate);
    }
    return (
      Twin.workoutKcal(_type, m, store.currentWeight, intensity: _intensity),
      _Method.met,
    );
  }

  void _reestimate() {
    if (_kcalEdited) return;
    _kcal.text = '${_estimate().$1}';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.upsertWorkout(
      Workout(
        id: widget.existing?.id ?? widget.store.newId(),
        date: _date,
        type: _type,
        intensity: _intensity,
        avgHr: int.tryParse(_hr.text),
        minutes: int.parse(_min.text),
        kcal: parseNum(_kcal.text)!.round(),
        note: _note.text.trim(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final method = _kcalEdited ? _Method.manual : _estimate().$2;
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.65);
    final hr = int.tryParse(_hr.text);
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in WorkoutType.values)
                    ChoiceChip(
                      avatar: Icon(workoutIcon(t), size: 18),
                      label: Text(t.label),
                      selected: _type == t,
                      onSelected: (_) => setState(() {
                        _type = t;
                        _reestimate();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              DateRow(
                date: _date,
                now: widget.store.now,
                onChanged: (d) => setState(() => _date = d),
              ),
              const SizedBox(height: 14),
              SegmentedButton<Intensity>(
                showSelectedIcon: false,
                segments: [
                  for (final i in Intensity.values)
                    ButtonSegment(value: i, label: Text(i.label)),
                ],
                selected: {_intensity},
                onSelectionChanged: (s) => setState(() {
                  _intensity = s.first;
                  _reestimate();
                }),
              ),
              const SizedBox(height: 4),
              Text(
                '${_intensity.hint} · MET ${fmtNum(_type.met(_intensity))}',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _min,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Süre',
                        suffixText: 'dk',
                      ),
                      onChanged: (_) => setState(_reestimate),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return (n == null || n < 1 || n > 600)
                            ? '1–600 dk'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _hr,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Ort. nabız',
                        suffixText: 'bpm',
                      ),
                      onChanged: (_) => setState(_reestimate),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final n = int.tryParse(v);
                        return (n == null || n < 60 || n > 220)
                            ? '60–220'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _kcal,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Yakılan',
                  suffixText: 'kcal',
                  suffixIcon: _kcalEdited
                      ? IconButton(
                          tooltip: 'Otomatik hesapla',
                          icon: const Icon(Icons.refresh),
                          onPressed: () => setState(() {
                            _kcalEdited = false;
                            _reestimate();
                          }),
                        )
                      : null,
                ),
                onChanged: (_) => setState(() => _kcalEdited = true),
                validator: (v) {
                  final n = parseNum(v ?? '');
                  return (n == null || n < 0 || n > 5000) ? '0–5000' : null;
                },
              ),
              const SizedBox(height: 8),
              _AccuracyNote(
                method: method,
                hrOutOfRange:
                    hr != null && method != _Method.heartRate && !_kcalEdited,
                isWeights: _type == WorkoutType.weights,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Not (isteğe bağlı)',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (widget.existing != null)
                    IconButton(
                      onPressed: () async {
                        if (await confirmDelete(context, 'Seans')) {
                          await widget.store.deleteWorkout(widget.existing!.id);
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

/// Explains how reliable the calorie number is for the chosen method.
class _AccuracyNote extends StatelessWidget {
  final _Method method;
  final bool hrOutOfRange;
  final bool isWeights;
  const _AccuracyNote({
    required this.method,
    required this.hrOutOfRange,
    required this.isWeights,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = switch (method) {
      _Method.heartRate => (
        Icons.favorite,
        AppColors.good,
        'Nabızdan hesaplandı (Keytel 2005): yaşın, kilon, cinsiyetin ve '
            'nabzınla kişiye özel. Tipik sapma ±%10–15.',
      ),
      _Method.manual => (
        Icons.edit_outlined,
        Colors.blueGrey,
        'Elle girdin. Saat/bant kullanıyorsan genelde en iyisi bu; '
            'yalnızca bilekten ölçülen değerler de ±%20 sapabilir.',
      ),
      _Method.met => (
        Icons.info_outline,
        Colors.orange,
        'Ortalama bir kişiye göre tahmin (MET × kilo × süre). Gerçek değer '
            'kondisyonuna ve tempona göre ±%20–30 sapabilir. Daha doğrusu '
            'için ortalama nabzını gir.'
            '${isWeights ? ' Ağırlıkta setler arası dinlenme dahil toplam süreyi yaz.' : ''}'
            '${hrOutOfRange ? ' (Nabız 90–200 arasında olmalı.)' : ''}',
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12, height: 1.35)),
        ),
      ],
    );
  }
}
