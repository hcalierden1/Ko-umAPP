import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';

/// Formats with Turkish decimal comma, dropping a trailing ",0".
String fmtNum(num v, {int digits = 1}) {
  final f = NumberFormat.decimalPatternDigits(
    locale: 'tr_TR',
    decimalDigits: digits,
  );
  var s = f.format(v);
  if (digits > 0 && s.endsWith(',${'0' * digits}')) {
    s = s.substring(0, s.length - digits - 1);
  }
  return s;
}

String fmtInt(num v) => NumberFormat.decimalPattern('tr_TR').format(v.round());

/// Accepts both "72,5" and "72.5".
double? parseNum(String s) =>
    double.tryParse(s.trim().replaceAll(' ', '').replaceAll(',', '.'));

String dayLabel(DateTime d, DateTime now) {
  if (sameDay(d, now)) return 'Bugün';
  if (sameDay(d, now.subtract(const Duration(days: 1)))) return 'Dün';
  return DateFormat('d MMMM EEEE').format(d);
}

IconData workoutIcon(WorkoutType t) => switch (t) {
  WorkoutType.walk => Icons.directions_walk,
  WorkoutType.run => Icons.directions_run,
  WorkoutType.cycle => Icons.directions_bike,
  WorkoutType.swim => Icons.pool,
  WorkoutType.weights => Icons.fitness_center,
  WorkoutType.hiit => Icons.local_fire_department,
  WorkoutType.elliptical => Icons.directions_run,
  WorkoutType.rowing => Icons.rowing,
  WorkoutType.stairs => Icons.stairs,
  WorkoutType.jumpRope => Icons.sports_gymnastics,
  WorkoutType.basketball => Icons.sports_basketball,
  WorkoutType.tennis => Icons.sports_tennis,
  WorkoutType.boxing => Icons.sports_mma,
  WorkoutType.dance => Icons.music_note,
  WorkoutType.football => Icons.sports_soccer,
  WorkoutType.yoga => Icons.self_improvement,
  WorkoutType.other => Icons.sports,
};

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Numeric text field with range validation.
class NumField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String suffix;
  final double min, max;
  final bool optional;
  final bool decimal;

  const NumField({
    super.key,
    required this.controller,
    required this.label,
    required this.suffix,
    required this.min,
    required this.max,
    this.optional = false,
    this.decimal = true,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        RegExp(decimal ? r'[0-9.,]' : r'[0-9]'),
      ),
    ],
    decoration: InputDecoration(labelText: label, suffixText: suffix),
    validator: (v) {
      if (v == null || v.trim().isEmpty) {
        return optional ? null : 'Gerekli';
      }
      final n = parseNum(v);
      if (n == null) return 'Sayı gir';
      if (n < min || n > max) return '${fmtNum(min)}–${fmtNum(max)} arası';
      return null;
    },
  );
}

/// Small label/value pair used in stat rows.
class Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const Stat(this.label, this.value, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 2),
        // Long values shrink instead of pushing the row off screen.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// A row of [Stat]s sharing the width equally (other children keep their
/// natural size), so it never overflows on narrow phones or large text.
class StatRow extends StatelessWidget {
  final List<Widget> children;
  const StatRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        c is Stat ? Expanded(child: c) : c,
      ],
    ],
  );
}

class EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyHint({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 48, color: c),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: c),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String what) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$what silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    ) ??
    false;
