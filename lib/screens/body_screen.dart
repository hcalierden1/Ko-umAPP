import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'measure_screen.dart';
import 'photos_screen.dart';
import 'progress_chart.dart';

class BodyScreen extends StatelessWidget {
  final TwinStore store;
  const BodyScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final p = store.profile!;
    final rate = Twin.weeklyRate(store.body, store.now);
    final first = store.body.isEmpty ? null : store.body.last;
    final latest = store.body.isEmpty ? null : store.body.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Kilo & Ölçü')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showBodySheet(context, store),
        icon: const Icon(Icons.monitor_weight_outlined),
        label: const Text('Tartıl'),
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
                    Stat('Trend kilo', '${fmtNum(store.currentWeight)} kg'),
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
                    Stat(
                      'Toplam',
                      first == null
                          ? '—'
                          : '${fmtNum(store.currentWeight - p.startWeightKg)} kg',
                    ),
                  ],
                ),
              ],
            ),
          ),
          ProgressChartCard(store: store),
          if (latest != null)
            SoftCard(
              child: StatRow(
                children: [
                  Stat(
                    'VKİ',
                    fmtNum(Twin.bmi(store.currentWeight, p.heightCm)),
                  ),
                  Stat('Son tartı', '${fmtNum(latest.weightKg)} kg'),
                  Stat('Kayıt', '${store.body.length}'),
                ],
              ),
            ),
          MeasurementsCard(store: store),
          PhotosCard(store: store),
          const SizedBox(height: 10),
          if (store.body.isNotEmpty) const SectionTitle('Tartı kayıtları'),
          for (final e in store.body)
            SoftCard(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              onTap: () => showBodySheet(context, store, existing: e),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dayLabel(e.date, store.now),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${fmtNum(e.weightKg)} kg',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showBodySheet(
  BuildContext context,
  TwinStore store, {
  BodyEntry? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _BodySheet(store: store, existing: existing),
  );
}

class _BodySheet extends StatefulWidget {
  final TwinStore store;
  final BodyEntry? existing;
  const _BodySheet({required this.store, this.existing});

  @override
  State<_BodySheet> createState() => _BodySheetState();
}

class _BodySheetState extends State<_BodySheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _w;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    String t(double? v) => v == null ? '' : fmtNum(v);
    _w = TextEditingController(
      text: t(e?.weightKg ?? widget.store.lastWeighIn),
    );
    _date = e?.date ?? widget.store.now;
  }

  @override
  void dispose() {
    _w.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.upsertBody(
      BodyEntry(
        id: widget.existing?.id ?? widget.store.newId(),
        date: _date,
        weightKg: parseNum(_w.text)!,
        // Circumferences now live in measurements; keep old values as they were.
        waistCm: widget.existing?.waistCm,
        hipCm: widget.existing?.hipCm,
        bodyFatPct: widget.existing?.bodyFatPct,
        neckCm: widget.existing?.neckCm,
        chestCm: widget.existing?.chestCm,
        thighCm: widget.existing?.thighCm,
        armCm: widget.existing?.armCm,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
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
            DateRow(
              date: _date,
              now: widget.store.now,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            NumField(
              controller: _w,
              label: 'Kilo',
              suffix: 'kg',
              min: 35,
              max: 300,
            ),
            const SizedBox(height: 8),
            const Text(
              'İpucu: Her sabah tuvaletten sonra, aç karnına tartıl. '
              'Bel, kalça gibi ölçüleri "Vücut ölçüleri" bölümünden kaydet.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.existing != null)
                  IconButton(
                    onPressed: () async {
                      if (await confirmDelete(context, 'Kayıt')) {
                        await widget.store.deleteBody(widget.existing!.id);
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
    );
  }
}

/// Tappable date row used in the entry sheets.
class DateRow extends StatelessWidget {
  final DateTime date;
  final DateTime now;
  final ValueChanged<DateTime> onChanged;
  const DateRow({
    super.key,
    required this.date,
    required this.now,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SoftCard(
    margin: EdgeInsets.zero,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    onTap: () async {
      final d = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
      );
      if (d != null) {
        onChanged(sameDay(d, now) ? now : DateTime(d.year, d.month, d.day, 12));
      }
    },
    child: Row(
      children: [
        const Icon(Icons.event_outlined),
        const SizedBox(width: 12),
        Expanded(child: Text(dayLabel(date, now))),
        Text(DateFormat('d MMM y').format(date)),
      ],
    ),
  );
}
