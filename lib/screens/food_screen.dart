import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/food_search.dart';
import '../models/food_item.dart';
import '../models/models.dart';
import '../services/open_food_facts.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/weight_chart.dart';
import 'food_search_screen.dart';

/// Shared Open Food Facts client.
final offApi = OpenFoodFacts();

class FoodScreen extends StatefulWidget {
  final TwinStore store;
  const FoodScreen({super.key, required this.store});

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  late DateTime _day = dayOf(widget.store.now);

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final eaten = store.intakeOn(_day);
    final burned = store.burnedOn(_day);
    final target = store.calorieTarget;
    final budget = target + burned;
    final left = budget - eaten;
    final entries = store.food.where((f) => sameDay(f.date, _day)).toList();
    final isToday = sameDay(_day, store.now);

    return Scaffold(
      appBar: AppBar(title: const Text('Beslenme')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showFoodSheet(context, store, day: _day),
        icon: const Icon(Icons.add),
        label: const Text('Yemek ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => setState(
                  () => _day = _day.subtract(const Duration(days: 1)),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                dayLabel(_day, store.now),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              IconButton(
                onPressed: isToday
                    ? null
                    : () => setState(
                        () => _day = _day.add(const Duration(days: 1)),
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          SoftCard(
            margin: EdgeInsets.zero,
            child: Row(
              children: [
                ProgressRing(
                  value: budget == 0 ? 0 : eaten / budget,
                  color: left < 0 ? AppColors.warn : null,
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        fmtInt(left.abs()),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        left < 0 ? 'kcal fazla' : 'kcal kaldı',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line('Hedef', target),
                      _line('+ Antrenman', burned),
                      _line('− Yenen', eaten),
                      const Divider(),
                      _line('Kalan', left, bold: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final meal in Meal.values) ...[
            const SizedBox(height: 14),
            SectionTitle(
              meal.label,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${fmtInt(entries.where((f) => f.meal == meal).fold(0, (s, f) => s + f.kcal))} kcal',
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        showFoodSheet(context, store, day: _day, meal: meal),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
            for (final f in entries.where((f) => f.meal == meal))
              SoftCard(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                onTap: () => showFoodSheet(context, store, existing: f),
                child: Row(
                  children: [
                    Expanded(child: Text(f.name)),
                    Text(
                      '${fmtInt(f.kcal)} kcal',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _line(String label, int v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          fmtInt(v),
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

Meal mealForHour(int h) {
  if (h < 11) return Meal.breakfast;
  if (h < 16) return Meal.lunch;
  if (h < 22) return Meal.dinner;
  return Meal.snack;
}

Future<void> showFoodSheet(
  BuildContext context,
  TwinStore store, {
  FoodEntry? existing,
  DateTime? day,
  Meal? meal,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _FoodSheet(store: store, existing: existing, day: day, meal: meal),
);

class _FoodSheet extends StatefulWidget {
  final TwinStore store;
  final FoodEntry? existing;
  final DateTime? day;
  final Meal? meal;
  const _FoodSheet({required this.store, this.existing, this.day, this.meal});

  @override
  State<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends State<_FoodSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _kcal;
  final _grams = TextEditingController();
  late Meal _meal;

  /// The food picked from search, while its per-100 g value applies.
  FoodItem? _picked;
  double? get _per100 => _picked?.kcalPer100;

  List<FoodItem> get _recent {
    final seen = <String>{};
    return [
      for (final f in widget.store.food)
        if (seen.add(f.name.toLowerCase()))
          FoodItem(
            name: f.name,
            portionKcal: f.kcal,
            source: FoodSource.recent,
            check: KcalCheck.unverified,
            checkNote: 'Daha önce girdiğin değer.',
          ),
    ];
  }

  Future<void> _openSearch({bool scan = false}) async {
    final p = await Navigator.push<FoodItem>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodSearchScreen(
          api: offApi,
          startWithScanner: scan,
          recent: _recent,
        ),
      ),
    );
    if (p == null || !mounted) return;
    setState(() {
      _name.text = p.title;
      if (p.kcalPer100 == null) {
        _picked = null;
        _kcal.text = '${p.portionKcal ?? ''}';
      } else {
        _picked = p;
        _grams.text = fmtNum(p.servingGrams ?? 100);
        _recalc();
      }
    });
  }

  void _recalc() {
    final g = parseNum(_grams.text);
    if (_per100 != null && g != null) {
      _kcal.text = '${(_per100! * g / 100).round()}';
    }
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _kcal = TextEditingController(text: e == null ? '' : '${e.kcal}');
    _meal = e?.meal ?? widget.meal ?? mealForHour(widget.store.now.hour);
  }

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _grams.dispose();
    super.dispose();
  }

  /// Recently logged foods first, then common home dishes.
  List<(String, int)> get _suggestions {
    final seen = <String>{};
    final out = <(String, int)>[];
    for (final f in widget.store.food) {
      if (seen.add(f.name.toLowerCase())) out.add((f.name, f.kcal));
      if (out.length >= 8) break;
    }
    for (final q in homeDishes) {
      if (seen.add(q.$1.toLowerCase())) out.add(q);
    }
    return out;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = widget.store;
    final e = widget.existing;
    DateTime date;
    if (e != null) {
      date = e.date;
    } else {
      final d = widget.day ?? store.now;
      date = sameDay(d, store.now)
          ? store.now
          : DateTime(d.year, d.month, d.day, 12);
    }
    await store.upsertFood(
      FoodEntry(
        id: e?.id ?? store.newId(),
        date: date,
        meal: _meal,
        name: _name.text.trim(),
        kcal: parseNum(_kcal.text)!.round(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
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
              SegmentedButton<Meal>(
                showSelectedIcon: false,
                segments: [
                  for (final m in Meal.values)
                    ButtonSegment(value: m, label: Text(m.label, maxLines: 1)),
                ],
                selected: {_meal},
                onSelectionChanged: (s) => setState(() => _meal = s.first),
              ),
              const SizedBox(height: 12),
              if (widget.existing == null) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _openSearch,
                        icon: const Icon(Icons.search),
                        label: const Text('Yiyecek ara'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _openSearch(scan: true),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Barkod'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Ne yedin?'),
                onChanged: (_) {
                  // Typing a different food drops the product's per-100 g value.
                  if (_picked != null) setState(() => _picked = null);
                },
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Yemeğin adını yaz'
                    : null,
              ),
              const SizedBox(height: 12),
              if (_per100 != null) ...[
                TextFormField(
                  controller: _grams,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Miktar',
                    suffixText: 'g / ml',
                    helperMaxLines: 3,
                    helperText:
                        '100 g = ${fmtInt(_per100!)} kcal · '
                        '${_picked!.source.label}'
                        '${_picked!.check == KcalCheck.verified ? ' ✓' : ''}',
                  ),
                  onChanged: (_) => setState(_recalc),
                  validator: (v) {
                    final n = parseNum(v ?? '');
                    return (n == null || n <= 0 || n > 3000) ? '1–3000' : null;
                  },
                ),
                if (_picked!.portions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final p in _picked!.portions)
                        ActionChip(
                          label: Text('${p.$1} (${fmtNum(p.$2)} g)'),
                          onPressed: () => setState(() {
                            _grams.text = fmtNum(p.$2);
                            _recalc();
                          }),
                        ),
                    ],
                  ),
                ],
                if (_picked!.check != KcalCheck.verified) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${_picked!.checkNote} Paketin etiketiyle karşılaştır; '
                    'farklıysa kaloriyi elle düzelt.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFE0A100),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _kcal,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kalori',
                  suffixText: 'kcal',
                ),
                validator: (v) {
                  final n = parseNum(v ?? '');
                  return (n == null || n < 0 || n > 5000) ? '0–5000' : null;
                },
              ),
              if (widget.existing == null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final s in _suggestions)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text('${s.$1} · ${s.$2}'),
                            onPressed: () => setState(() {
                              _picked = null;
                              _name.text = s.$1;
                              _kcal.text = '${s.$2}';
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  if (widget.existing != null)
                    IconButton(
                      onPressed: () async {
                        if (await confirmDelete(context, 'Kayıt')) {
                          await widget.store.deleteFood(widget.existing!.id);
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
