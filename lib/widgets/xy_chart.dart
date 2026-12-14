import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'common.dart';
import 'weight_chart.dart' show ChartPoint;

/// One line on an [XyChart].
class XySeries {
  final String label;
  final Color color;
  final List<ChartPoint> points; // any order
  /// Draw a connecting line (otherwise dots only).
  final bool line;
  final bool dots;
  const XySeries(
    this.label,
    this.color,
    this.points, {
    this.line = true,
    this.dots = true,
  });
}

/// Date (x) against value (y) with labelled axes, grid and a touch readout.
class XyChart extends StatefulWidget {
  final List<XySeries> series;

  /// Shown next to the y labels, e.g. "kg", "cm", "%".
  final String unit;
  final double? goal;
  final String goalLabel;
  final double height;

  /// Draw a line at 0 (for percent-change charts).
  final bool zeroLine;

  const XyChart({
    super.key,
    required this.series,
    required this.unit,
    this.goal,
    this.goalLabel = 'Hedef',
    this.height = 230,
    this.zeroLine = false,
  });

  @override
  State<XyChart> createState() => _XyChartState();
}

const _left = 44.0, _right = 12.0, _top = 22.0, _bottom = 24.0;

class _XyChartState extends State<XyChart> {
  DateTime? _sel;

  @override
  void didUpdateWidget(XyChart old) {
    super.didUpdateWidget(old);
    if (old.series != widget.series) _sel = null;
  }

  List<DateTime> get _days {
    final s = <DateTime>{
      for (final x in widget.series)
        for (final p in x.points) DateTime(p.day.year, p.day.month, p.day.day),
    }.toList()..sort();
    return s;
  }

  void _pick(double dx, double width) {
    final days = _days;
    if (days.isEmpty) return;
    final r = _Range.of(widget);
    final w = width - _left - _right;
    final t = ((dx - _left) / w).clamp(0.0, 1.0);
    final target = r.minX.add(
      Duration(
        milliseconds: (r.maxX.difference(r.minX).inMilliseconds * t).round(),
      ),
    );
    var best = days.first;
    for (final d in days) {
      if ((d.difference(target).inMinutes).abs() <
          (best.difference(target).inMinutes).abs()) {
        best = d;
      }
    }
    if (best != _sel) setState(() => _sel = best);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.series.every((s) => s.points.isEmpty)) {
      return SizedBox(
        height: widget.height,
        child: const EmptyHint(icon: Icons.show_chart, text: 'Henüz veri yok'),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition.dx, c.maxWidth),
          onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, c.maxWidth),
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: CustomPaint(
              painter: _XyPainter(
                chart: widget,
                selected: _sel,
                grid: scheme.onSurface.withValues(alpha: 0.08),
                axis: scheme.onSurface.withValues(alpha: 0.25),
                label: scheme.onSurface.withValues(alpha: 0.6),
                tipBg: scheme.inverseSurface,
                tipFg: scheme.onInverseSurface,
                goalColor: const Color(0xFF16A34A),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Range {
  final DateTime minX, maxX;
  final double minY, maxY, step;
  const _Range(this.minX, this.maxX, this.minY, this.maxY, this.step);

  static _Range of(XyChart c) {
    final pts = [for (final s in c.series) ...s.points];
    var minX = pts.first.day, maxX = pts.first.day;
    var lo = pts.first.value, hi = pts.first.value;
    for (final p in pts) {
      if (p.day.isBefore(minX)) minX = p.day;
      if (p.day.isAfter(maxX)) maxX = p.day;
      lo = math.min(lo, p.value);
      hi = math.max(hi, p.value);
    }
    if (c.goal != null) {
      lo = math.min(lo, c.goal!);
      hi = math.max(hi, c.goal!);
    }
    if (c.zeroLine) {
      lo = math.min(lo, 0);
      hi = math.max(hi, 0);
    }
    minX = DateTime(minX.year, minX.month, minX.day);
    maxX = DateTime(maxX.year, maxX.month, maxX.day);
    if (!maxX.isAfter(minX)) {
      minX = minX.subtract(const Duration(days: 3));
      maxX = maxX.add(const Duration(days: 3));
    }
    // "Nice" y step so labels are round numbers.
    var span = hi - lo;
    if (span < 1) {
      lo -= 0.5;
      hi += 0.5;
      span = hi - lo;
    }
    final raw = span / 4;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final step = [1, 2, 2.5, 5, 10]
        .map((m) => m * mag)
        .firstWhere((s) => s >= raw, orElse: () => 10 * mag)
        .toDouble();
    final minY = (lo / step).floor() * step;
    var maxY = (hi / step).ceil() * step;
    if (maxY - minY < step * 2) maxY = minY + step * 2;
    return _Range(minX, maxX, minY, maxY, step);
  }
}

class _XyPainter extends CustomPainter {
  final XyChart chart;
  final DateTime? selected;
  final Color grid, axis, label, tipBg, tipFg, goalColor;

  _XyPainter({
    required this.chart,
    required this.selected,
    required this.grid,
    required this.axis,
    required this.label,
    required this.tipBg,
    required this.tipFg,
    required this.goalColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = _Range.of(chart);
    final w = size.width - _left - _right;
    final h = size.height - _top - _bottom;
    final spanMs = r.maxX.difference(r.minX).inMilliseconds.toDouble();
    double x(DateTime d) =>
        _left +
        DateTime(d.year, d.month, d.day).difference(r.minX).inMilliseconds /
            spanMs *
            w;
    double y(double v) => _top + (r.maxY - v) / (r.maxY - r.minY) * h;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    final axisPaint = Paint()
      ..color = axis
      ..strokeWidth = 1.2;

    // Y axis: grid lines + labels, unit on top.
    final digits = r.step < 1 ? 1 : 0;
    for (var v = r.minY; v <= r.maxY + r.step / 2; v += r.step) {
      final yy = y(v);
      canvas.drawLine(
        Offset(_left, yy),
        Offset(size.width - _right, yy),
        gridPaint,
      );
      _text(
        canvas,
        fmtNum(v, digits: digits),
        Offset(0, yy - 7),
        label,
        11,
        width: _left - 6,
        align: TextAlign.right,
      );
    }
    _text(
      canvas,
      chart.unit,
      const Offset(0, 0),
      label,
      11,
      width: _left - 6,
      align: TextAlign.right,
      bold: true,
    );

    // X axis: up to 4 date ticks.
    final days = r.maxX.difference(r.minX).inDays;
    final fmt = DateFormat(days > 300 ? 'MMM yy' : 'd MMM');
    final ticks = math.min(4, math.max(1, days));
    for (var i = 0; i <= ticks; i++) {
      final d = r.minX.add(
        Duration(
          milliseconds: (r.maxX.difference(r.minX).inMilliseconds * i / ticks)
              .round(),
        ),
      );
      final xx = x(d);
      canvas.drawLine(Offset(xx, _top), Offset(xx, _top + h), gridPaint);
      final align = i == 0
          ? TextAlign.left
          : i == ticks
          ? TextAlign.right
          : TextAlign.center;
      final lx = align == TextAlign.left
          ? xx
          : align == TextAlign.right
          ? xx - 70
          : xx - 35;
      _text(
        canvas,
        fmt.format(d),
        Offset(lx, _top + h + 6),
        label,
        11,
        width: 70,
        align: align,
      );
    }
    canvas.drawLine(Offset(_left, _top), Offset(_left, _top + h), axisPaint);
    canvas.drawLine(
      Offset(_left, _top + h),
      Offset(size.width - _right, _top + h),
      axisPaint,
    );

    if (chart.zeroLine) {
      canvas.drawLine(
        Offset(_left, y(0)),
        Offset(size.width - _right, y(0)),
        axisPaint,
      );
    }
    if (chart.goal != null) {
      final gy = y(chart.goal!);
      _dashed(
        canvas,
        Offset(_left, gy),
        Offset(size.width - _right, gy),
        Paint()
          ..color = goalColor.withValues(alpha: 0.85)
          ..strokeWidth = 1.5,
      );
      _text(
        canvas,
        chart.goalLabel,
        Offset(size.width - _right - 60, gy - 16),
        goalColor,
        11,
        width: 60,
        align: TextAlign.right,
      );
    }

    // Series.
    for (final s in chart.series) {
      final pts = [...s.points]..sort((a, b) => a.day.compareTo(b.day));
      if (pts.isEmpty) continue;
      if (s.line && pts.length > 1) {
        final path = Path()..moveTo(x(pts.first.day), y(pts.first.value));
        for (final p in pts.skip(1)) {
          path.lineTo(x(p.day), y(p.value));
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = s.color
            ..strokeWidth = 2.5
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      }
      if (s.dots || pts.length == 1) {
        final fill = Paint()..color = s.color;
        for (final p in pts) {
          canvas.drawCircle(
            Offset(x(p.day), y(p.value)),
            s.line ? 3.5 : 3,
            fill,
          );
        }
      }
    }

    // Touch readout.
    final sel = selected;
    if (sel == null) return;
    final sx = x(sel);
    canvas.drawLine(Offset(sx, _top), Offset(sx, _top + h), axisPaint);
    final lines = <(Color, String)>[];
    final hitY = <double>[];
    for (final s in chart.series) {
      for (final p in s.points) {
        if (p.day.year == sel.year &&
            p.day.month == sel.month &&
            p.day.day == sel.day) {
          canvas.drawCircle(
            Offset(sx, y(p.value)),
            5.5,
            Paint()..color = s.color,
          );
          canvas.drawCircle(
            Offset(sx, y(p.value)),
            5.5,
            Paint()
              ..color = tipFg
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          hitY.add(y(p.value));
          lines.add((s.color, '${s.label}: ${fmtNum(p.value)} ${chart.unit}'));
          break;
        }
      }
    }
    if (lines.isEmpty) return;
    const pad = 8.0, lh = 16.0, tw = 150.0;
    final th = pad * 2 + lh * (lines.length + 1);
    var tx = sx + 10;
    if (tx + tw > size.width) tx = sx - 10 - tw;
    // Keep the box off the highlighted points: top or bottom of the plot.
    final mid = _top + h / 2;
    final ty = hitY.every((v) => v >= mid) ? _top + 4 : _top + h - th - 4;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(tx, ty, tw, th),
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, Paint()..color = tipBg.withValues(alpha: 0.92));
    _text(
      canvas,
      DateFormat('d MMMM y').format(sel),
      Offset(tx + pad, ty + pad),
      tipFg,
      11.5,
      width: tw - pad * 2,
      bold: true,
    );
    for (var i = 0; i < lines.length; i++) {
      final ly = ty + pad + lh * (i + 1);
      canvas.drawCircle(
        Offset(tx + pad + 4, ly + 7),
        4,
        Paint()..color = lines[i].$1,
      );
      _text(
        canvas,
        lines[i].$2,
        Offset(tx + pad + 13, ly),
        tipFg,
        11.5,
        width: tw - pad * 2 - 13,
      );
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint p) {
    final len = (b - a).distance;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += 12) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + 7, len), p);
    }
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    Color c,
    double size, {
    double width = 80,
    TextAlign align = TextAlign.left,
    bool bold = false,
  }) {
    final pb =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontSize: size,
              textAlign: align,
              maxLines: 1,
              ellipsis: '…',
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: c,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          )
          ..addText(s);
    final p = pb.build()..layout(ui.ParagraphConstraints(width: width));
    canvas.drawParagraph(p, at);
  }

  @override
  bool shouldRepaint(covariant _XyPainter old) =>
      old.chart != chart || old.selected != selected;
}
