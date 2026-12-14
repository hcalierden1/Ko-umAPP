import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../models/measurement.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/weight_chart.dart' show ChartPoint;
import '../widgets/xy_chart.dart';
import 'body_screen.dart' show DateRow;

/// How often measuring is suggested; circumferences change slowly.
const measureEvery = Duration(days: 14);

/// Latest value of every measure with its change, plus "add" / "history".
class MeasurementsCard extends StatelessWidget {
  final TwinStore store;
  const MeasurementsCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      _gaining = store.profile?.gaining ?? false;
      return _build(context);
    },
  );

  Widget _build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final all = store.measurements;
    final last = all.isEmpty ? null : all.first;
    final since = last == null
        ? null
        : dayOf(store.now).difference(dayOf(last.date)).inDays;
    final due = since == null || since >= measureEvery.inDays;
    final tracked = [
      for (final f in MeasureField.values)
        if (store.measureHistory(f).isNotEmpty) f,
    ];

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Vücut ölçüleri',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (all.isNotEmpty)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MeasureHistoryScreen(store: store),
                    ),
                  ),
                  child: const Text('Geçmiş'),
                ),
            ],
          ),
          Text(
            last == null
                ? 'Henüz ölçü kaydın yok. Mezurayla ölçüp kaydet; değişimini burada takip et.'
                : since == 0
                ? 'Son ölçüm bugün.'
                : 'Son ölçüm $since gün önce'
                      '${due ? ' · yeniden ölçme zamanı (2 haftada bir önerilir)' : ''}.',
            style: TextStyle(
              fontSize: 12.5,
              color: due && last != null ? AppColors.warn : muted,
            ),
          ),
          if (tracked.isNotEmpty) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final w = (c.maxWidth - 16) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in tracked)
                      SizedBox(
                        width: w,
                        child: _Tile(
                          field: f,
                          history: store.measureHistory(f),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  MeasureHistoryScreen(store: store, field: f),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => showMeasureSheet(context, store),
              icon: const Icon(Icons.straighten),
              label: const Text('Ölçü ekle'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final MeasureField field;
  final List<(DateTime, double)> history;
  final VoidCallback onTap;
  const _Tile({
    required this.field,
    required this.history,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = history.last.$2;
    final diff = history.length < 2 ? null : v - history.first.$2;
    return Material(
      color: scheme.onSurface.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                field.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Text(
                '${field.unit == '%' ? '%' : ''}${fmtNum(v)}${field.unit == 'cm' ? ' cm' : ''}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                diff == null ? 'ilk ölçüm' : _signed(diff, field),
                style: TextStyle(
                  fontSize: 11.5,
                  color:
                      diffColor(field, diff) ??
                      scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _signed(double d, MeasureField f) {
  if (d.abs() < 0.05) return 'değişmedi';
  final u = f.unit == '%' ? ' puan' : ' cm';
  return '${d > 0 ? '+' : '−'}${fmtNum(d.abs())}$u';
}

/// Whether the user is gaining weight (set from the profile).
bool _gaining = false;

/// Green when the change is progress toward the user's goal.
Color? diffColor(MeasureField f, double? d) {
  if (d == null || d.abs() < 0.05) return null;
  int? better; // -1: smaller is better, +1: bigger is better
  if (_gaining) {
    better = switch (f) {
      MeasureField.waist || MeasureField.bodyFat => -1,
      MeasureField.shoulder ||
      MeasureField.chest ||
      MeasureField.armRight ||
      MeasureField.armLeft ||
      MeasureField.thighRight ||
      MeasureField.thighLeft ||
      MeasureField.calfRight ||
      MeasureField.calfLeft => 1,
      _ => null,
    };
  } else if (f.lowerIsBetter) {
    better = -1;
  }
  if (better == null) return null;
  return d * better > 0 ? AppColors.good : AppColors.warn;
}

/// All sessions plus the chart of one measure.
class MeasureHistoryScreen extends StatefulWidget {
  final TwinStore store;
  final MeasureField? field;
  const MeasureHistoryScreen({super.key, required this.store, this.field});

  @override
  State<MeasureHistoryScreen> createState() => _MeasureHistoryScreenState();
}

class _MeasureHistoryScreenState extends State<MeasureHistoryScreen> {
  late MeasureField? _field = widget.field;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        _gaining = widget.store.profile?.gaining ?? false;
        final store = widget.store;
        final muted = Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: 0.6);
        final tracked = [
          for (final f in MeasureField.values)
            if (store.measureHistory(f).isNotEmpty) f,
        ];
        final field = tracked.contains(_field)
            ? _field!
            : (tracked.isEmpty ? null : tracked.first);
        final h = field == null
            ? const <(DateTime, double)>[]
            : store.measureHistory(field);
        final pts = [for (final (d, v) in h) ChartPoint(dayOf(d), v)];

        return Scaffold(
          appBar: AppBar(title: const Text('Ölçü geçmişi')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showMeasureSheet(context, store),
            icon: const Icon(Icons.straighten),
            label: const Text('Ölçü ekle'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            children: [
              if (field != null) ...[
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in tracked)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.label),
                            selected: f == field,
                            onSelected: (_) => setState(() => _field = f),
                          ),
                        ),
                    ],
                  ),
                ),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatRow(
                        children: [
                          Stat('Şimdi', '${fmtNum(h.last.$2)} ${field.unit}'),
                          Stat('İlk', '${fmtNum(h.first.$2)} ${field.unit}'),
                          Stat(
                            'Değişim',
                            h.length < 2
                                ? '—'
                                : _signed(h.last.$2 - h.first.$2, field),
                            color: diffColor(
                              field,
                              h.length < 2 ? null : h.last.$2 - h.first.$2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (pts.length < 2)
                        Text(
                          'Grafik için en az iki ölçüm gerekir.',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        )
                      else
                        XyChart(
                          unit: field.unit,
                          height: 200,
                          series: [
                            XySeries(
                              field.label,
                              Theme.of(context).colorScheme.primary,
                              pts,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              if (store.measurements.isEmpty)
                const EmptyHint(
                  icon: Icons.straighten,
                  text: 'Henüz ölçü kaydı yok',
                )
              else
                const SectionTitle('Kayıtlar'),
              for (final m in store.measurements)
                SoftCard(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  onTap: () => showMeasureSheet(context, store, existing: m),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${dayLabel(m.date, store.now)} · ${DateFormat('d MMM y').format(m.date)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                for (final f in MeasureField.values)
                                  if (m[f] != null)
                                    '${f.leftPair != null || f.isLeft ? f.label : f.label.split(' ').first} ${fmtNum(m[f]!)}${f.unit == '%' ? '%' : ''}',
                              ].join(' · '),
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit_outlined, size: 18),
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

Future<void> showMeasureSheet(
  BuildContext context,
  TwinStore store, {
  Measurement? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MeasureSheet(store: store, existing: existing),
  );
}

class _MeasureSheet extends StatefulWidget {
  final TwinStore store;
  final Measurement? existing;
  const _MeasureSheet({required this.store, this.existing});

  @override
  State<_MeasureSheet> createState() => _MeasureSheetState();
}

class _MeasureSheetState extends State<_MeasureSheet> {
  final _form = GlobalKey<FormState>();
  late final Map<MeasureField, TextEditingController> _c;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _c = {
      for (final f in MeasureField.values)
        f: TextEditingController(text: e?[f] == null ? '' : fmtNum(e![f]!)),
    };
    _date = e?.date ?? widget.store.now;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(MeasureField f) => NumField(
    controller: _c[f]!,
    label: f.label,
    suffix: f.unit,
    min: f.min,
    max: f.max,
    optional: true,
  );

  /// Previous value of a field, shown as a hint while typing the new one.
  double? _previous(MeasureField f) {
    for (final m in widget.store.measurements) {
      if (m.id == widget.existing?.id || !m.date.isBefore(_date)) continue;
      if (m[f] != null) return m[f];
    }
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final values = <MeasureField, double>{
      for (final e in _c.entries)
        if (parseNum(e.value.text) != null) e.key: parseNum(e.value.text)!,
    };
    if (values.isEmpty) {
      setState(() => _error = 'En az bir ölçü gir.');
      return;
    }
    await widget.store.upsertMeasurement(
      Measurement(
        id: widget.existing?.id ?? widget.store.newId(),
        date: _date,
        values: values,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final sex = widget.store.profile?.sex;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Every field stays built (not a lazy list) so that the form
              // validates values the user has scrolled past.
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.existing == null
                            ? 'Ölçü ekle'
                            : 'Ölçüyü düzenle',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sabah, aç karnına ve esnemeyen bir mezurayla ölç. Yalnızca '
                        'ölçtüklerini doldur; boş bıraktıkların kaydedilmez.',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                      const SizedBox(height: 12),
                      DateRow(
                        date: _date,
                        now: widget.store.now,
                        onChanged: (d) => setState(() => _date = d),
                      ),
                      for (final f in MeasureField.values)
                        if (!f.isLeft) ...[
                          const SizedBox(height: 12),
                          if (f.leftPair case final l?)
                            // Right and left side by side.
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _field(f)),
                                const SizedBox(width: 10),
                                Expanded(child: _field(l)),
                              ],
                            )
                          else
                            _field(f),
                          Padding(
                            padding: const EdgeInsets.only(left: 12, top: 4),
                            child: Text(
                              [
                                f == MeasureField.waist && sex == Sex.female
                                    ? 'Belin en ince yerinden, karnını içine çekmeden.'
                                    : f.hint,
                                for (final x in [f, ?f.leftPair])
                                  if (_previous(x) != null)
                                    '${f.leftPair == null ? 'Önceki' : 'Önceki ${x.label.split(' ').first.toLowerCase()}'}: '
                                        '${fmtNum(_previous(x)!)} ${x.unit}',
                              ].join('  ·  '),
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
              ),
              // Save stays in reach without scrolling.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.warn),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (widget.existing != null)
                          IconButton(
                            tooltip: 'Sil',
                            onPressed: () async {
                              if (await confirmDelete(context, 'Ölçü kaydı')) {
                                await widget.store.deleteMeasurement(
                                  widget.existing!.id,
                                );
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
            ],
          ),
        ),
      ),
    );
  }
}
