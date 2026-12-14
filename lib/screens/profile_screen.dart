import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// First-run setup and later profile editing.
class ProfileScreen extends StatefulWidget {
  final TwinStore store;
  final bool firstRun;
  const ProfileScreen({super.key, required this.store, this.firstRun = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _height, _start, _goal;
  late Sex _sex;
  late DateTime _birth;
  late Activity _activity;
  late int _deficit;
  late GoalKind _goalKind;
  String? _goalError;

  @override
  void initState() {
    super.initState();
    final p = widget.store.profile;
    _name = TextEditingController(text: p?.name ?? '');
    _height = TextEditingController(text: p == null ? '' : fmtNum(p.heightCm));
    _start = TextEditingController(
      text: p == null ? '' : fmtNum(p.startWeightKg),
    );
    _goal = TextEditingController(
      text: p == null ? '' : fmtNum(p.goalWeightKg),
    );
    _sex = p?.sex ?? Sex.male;
    _birth = p?.birthDate ?? DateTime(1995, 1, 1);
    _activity = p?.activity ?? Activity.light;
    _deficit = p?.plannedDeficit ?? 500;
    _goalKind = p?.goal ?? GoalKind.lose;
  }

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _start.dispose();
    _goal.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final start = parseNum(_start.text)!, goal = parseNum(_goal.text)!;
    final wrongWay = _goalKind == GoalKind.gain ? goal <= start : goal >= start;
    setState(
      () => _goalError = wrongWay
          ? (_goalKind == GoalKind.gain
                ? 'Kilo almak için hedef kilo şu anki kilodan büyük olmalı.'
                : 'Kilo vermek için hedef kilo şu anki kilodan küçük olmalı.')
          : null,
    );
    if (wrongWay) return;
    final old = widget.store.profile;
    final p = Profile(
      name: _name.text.trim(),
      sex: _sex,
      birthDate: _birth,
      heightCm: parseNum(_height.text)!,
      startWeightKg: parseNum(_start.text)!,
      goalWeightKg: parseNum(_goal.text)!,
      activity: _activity,
      plannedDeficit: _deficit,
      startedAt: old?.startedAt ?? widget.store.now,
      goal: _goalKind,
    );
    await widget.store.setProfile(p, addFirstWeighIn: widget.firstRun);
    if (mounted && !widget.firstRun) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstRun ? "Koçum'a hoş geldin" : 'Profil'),
        automaticallyImplyLeading: !widget.firstRun,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            if (widget.firstRun)
              Text(
                'Koçun; vücudunun basit bir enerji modeli. Kilonu, '
                'antrenmanlarını ve yediklerini kaydettikçe seni daha iyi '
                'tanır ve geleceğini tahmin eder.',
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.7),
                  height: 1.4,
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Adın'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Adını yaz' : null,
            ),
            const SizedBox(height: 14),
            SegmentedButton<Sex>(
              segments: const [
                ButtonSegment(value: Sex.male, label: Text('Erkek')),
                ButtonSegment(value: Sex.female, label: Text('Kadın')),
              ],
              selected: {_sex},
              onSelectionChanged: (s) => setState(() => _sex = s.first),
            ),
            const SizedBox(height: 14),
            SoftCard(
              margin: EdgeInsets.zero,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _birth,
                  firstDate: DateTime(1930),
                  lastDate: DateTime(widget.store.now.year - 12),
                  initialDatePickerMode: DatePickerMode.year,
                );
                if (d != null) setState(() => _birth = d);
              },
              child: Row(
                children: [
                  const Icon(Icons.cake_outlined),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Doğum tarihi')),
                  Text(
                    DateFormat('d MMMM y').format(_birth),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            NumField(
              controller: _height,
              label: 'Boy',
              suffix: 'cm',
              min: 120,
              max: 230,
            ),
            const SizedBox(height: 18),
            const SectionTitle('Hedefin'),
            SegmentedButton<GoalKind>(
              segments: const [
                ButtonSegment(
                  value: GoalKind.lose,
                  label: Text('Kilo vermek'),
                  icon: Icon(Icons.trending_down),
                ),
                ButtonSegment(
                  value: GoalKind.gain,
                  label: Text('Kilo almak'),
                  icon: Icon(Icons.trending_up),
                ),
              ],
              selected: {_goalKind},
              onSelectionChanged: (s) => setState(() {
                if (s.first == _goalKind) return;
                _goalKind = s.first;
                _goalError = null;
                // Sensible default pace for the new direction.
                _deficit = _goalKind == GoalKind.gain ? 300 : 500;
              }),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: NumField(
                    controller: _start,
                    label: widget.firstRun
                        ? 'Şu anki kilo'
                        : 'Başlangıç kilosu',
                    suffix: 'kg',
                    min: 35,
                    max: 300,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: NumField(
                    controller: _goal,
                    label: 'Hedef kilo',
                    suffix: 'kg',
                    min: 35,
                    max: 300,
                  ),
                ),
              ],
            ),
            if (_goalError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _goalError!,
                  style: const TextStyle(color: AppColors.warn, fontSize: 13),
                ),
              ),
            const SizedBox(height: 22),
            const SectionTitle('Günlük hareketin (spor hariç)'),
            RadioGroup<Activity>(
              groupValue: _activity,
              onChanged: (v) => setState(() => _activity = v!),
              child: Column(
                children: [
                  for (final a in Activity.values)
                    RadioListTile<Activity>(
                      value: a,
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.label),
                      subtitle: Text(a.hint),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_goalKind == GoalKind.lose) ...[
              const SectionTitle('Kilo verme temposu'),
              Text(
                'Günde $_deficit kcal açık ≈ haftada '
                '${fmtNum(_deficit * 7 / kcalPerKg)} kg',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                value: _deficit.clamp(250, 1000).toDouble(),
                min: 250,
                max: 1000,
                divisions: 6,
                label: '$_deficit kcal',
                onChanged: (v) => setState(() => _deficit = v.round()),
              ),
              Text(
                _deficit > 750
                    ? 'Hızlı tempo: kas kaybı ve yorgunluk riski artar. '
                          'Proteini yüksek tut, doktoruna danış.'
                    : 'Sürdürülebilir tempo. Haftada vücut ağırlığının '
                          '%0,5–1\'i ideal aralık.',
                style: TextStyle(
                  fontSize: 13,
                  color: _deficit > 750
                      ? AppColors.warn
                      : scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ] else ...[
              const SectionTitle('Kilo alma temposu'),
              Text(
                'Günde $_deficit kcal fazla ≈ haftada '
                '${fmtNum(_deficit * 7 / kcalPerKg)} kg',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                value: _deficit.clamp(100, 700).toDouble(),
                min: 100,
                max: 700,
                divisions: 6,
                label: '$_deficit kcal',
                onChanged: (v) => setState(() => _deficit = v.round()),
              ),
              Text(
                _deficit > 500
                    ? 'Hızlı tempo: fazlası kas değil çoğunlukla yağ olarak '
                          'birikir. Günde 250–500 kcal fazla yeterli.'
                    : 'Kas ağırlıklı kilo için iyi tempo. Ağırlık antrenmanı '
                          'yap ve kilogram başına günde 1,6–2,2 g protein al.',
                style: TextStyle(
                  fontSize: 13,
                  color: _deficit > 500
                      ? AppColors.warn
                      : scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _save,
              child: Text(widget.firstRun ? 'Başla' : 'Kaydet'),
            ),
            if (!widget.firstRun) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _confirmReset,
                style: TextButton.styleFrom(foregroundColor: AppColors.warn),
                child: const Text('Tüm verileri sil'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tüm veriler silinsin mi?'),
        content: const Text(
          'Profilin, kilo, antrenman ve beslenme kayıtların kalıcı olarak '
          'silinir. Bu geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.warn),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.store.resetAll();
      if (mounted) Navigator.pop(context);
    }
  }
}
