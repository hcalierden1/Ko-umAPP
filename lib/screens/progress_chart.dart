import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/twin.dart';
import '../models/measurement.dart';
import '../theme.dart';
import '../widgets/weight_chart.dart' show ChartPoint;
import '../widgets/xy_chart.dart';

/// Distinct colours for the compare view (readable in light and dark).
const _palette = [
  Color(0xFF2563EB), // blue
  Color(0xFFF59E0B), // amber
  Color(0xFF16A34A), // green
  Color(0xFFDC2626), // red
  Color(0xFF9333EA), // purple
  Color(0xFF0891B2), // cyan
  Color(0xFFDB2777), // pink
  Color(0xFF65A30D), // lime
  Color(0xFF78716C), // stone
  Color(0xFFEA580C), // orange
];

/// What the chart shows: weight, one measure, or everything as % change.
sealed class ChartPick {
  const ChartPick();
}

class WeightPick extends ChartPick {
  const WeightPick();
  @override
  bool operator ==(Object other) => other is WeightPick;
  @override
  int get hashCode => 1;
}

class MeasurePick extends ChartPick {
  final MeasureField field;
  const MeasurePick(this.field);
  @override
  bool operator ==(Object other) =>
      other is MeasurePick && other.field == field;
  @override
  int get hashCode => field.hashCode;
}

class ComparePick extends ChartPick {
  const ComparePick();
  @override
  bool operator ==(Object other) => other is ComparePick;
  @override
  int get hashCode => 2;
}

/// Weight and body measurements over time on a date/value chart.
class ProgressChartCard extends StatefulWidget {
  final TwinStore store;
  final ChartPick initial;
  const ProgressChartCard({
    super.key,
    required this.store,
    this.initial = const WeightPick(),
  });

  @override
  State<ProgressChartCard> createState() => _ProgressChartCardState();
}

class _ProgressChartCardState extends State<ProgressChartCard> {
  late ChartPick _pick = widget.initial;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final fields = [
      for (final f in MeasureField.values)
        if (store.measureHistory(f).isNotEmpty) f,
    ];
    final options = <(ChartPick, String)>[
      (const WeightPick(), 'Kilo'),
      for (final f in fields) (MeasurePick(f), f.label),
      if (_compareSeries(store).length >= 2)
        (const ComparePick(), 'Karşılaştır'),
    ];
    final pick = options.any((o) => o.$1 == _pick) ? _pick : const WeightPick();

    late final Widget chart;
    late final String note;
    switch (pick) {
      case WeightPick():
        final t = Twin.trend(store.body);
        chart = XyChart(
          unit: 'kg',
          goal: store.profile?.goalWeightKg,
          series: [
            XySeries('Tartı', scheme.onSurface.withValues(alpha: 0.35), [
              for (final p in t) ChartPoint(p.day, p.weight),
            ], line: false),
            XySeries('Trend', scheme.primary, [
              for (final p in t) ChartPoint(p.day, p.trend),
            ], dots: false),
          ],
        );
        note =
            'Gri noktalar tartılar, çizgi trend. Günlük ±1 kg oynama '
            'normaldir; trende bak.';
      case MeasurePick(:final field):
        final h = store.measureHistory(field);
        chart = XyChart(
          unit: field.unit,
          series: [
            XySeries(field.label, scheme.primary, [
              for (final (d, v) in h) ChartPoint(d, v),
            ]),
          ],
        );
        note = h.length < 2
            ? 'Çizgi için en az iki ölçüm gerekir.'
            : '${h.length} ölçüm. Noktaya dokunarak değerleri gör.';
      case ComparePick():
        chart = XyChart(
          unit: '%',
          zeroLine: true,
          series: _compareSeries(store),
        );
        note =
            'Her ölçünün ilk kaydına göre yüzde değişimi. 0 çizgisinin '
            'altı azalma demek.';
    }

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Değişim grafiği',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (p, label) in options)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: p == pick,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _pick = p),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          chart,
          if (pick is ComparePick) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final s in _compareSeries(store))
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: s.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(s.label, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(note, style: TextStyle(fontSize: 12, color: muted)),
        ],
      ),
    );
  }

  /// Every series with at least two values, as % change from its first value.
  List<XySeries> _compareSeries(TwinStore store) {
    List<ChartPoint> pct(List<(DateTime, double)> h) => [
      for (final (d, v) in h) ChartPoint(d, (v / h.first.$2 - 1) * 100),
    ];
    final out = <XySeries>[];
    final t = Twin.trend(store.body);
    if (t.length >= 2) {
      out.add(
        XySeries(
          'Kilo',
          _palette[0],
          pct([for (final p in t) (p.day, p.trend)]),
          dots: false,
        ),
      );
    }
    var i = 1;
    for (final f in MeasureField.values) {
      final h = store.measureHistory(f);
      if (h.length < 2 || h.first.$2 == 0) continue;
      out.add(XySeries(f.label, _palette[i++ % _palette.length], pct(h)));
    }
    return out;
  }
}
