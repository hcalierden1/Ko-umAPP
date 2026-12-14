import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';

class ChartPoint {
  final DateTime day;
  final double value;
  const ChartPoint(this.day, this.value);
}

/// Weight over time: raw weigh-ins as dots, smoothed trend as a line, the
/// twin's projection(s) dashed and the goal as a horizontal guide.
class WeightChart extends StatelessWidget {
  final List<ChartPoint> raw;
  final List<ChartPoint> trend;
  final List<ChartPoint> projection;
  final List<ChartPoint> altProjection;
  final double? goal;
  final double height;

  const WeightChart({
    super.key,
    this.raw = const [],
    this.trend = const [],
    this.projection = const [],
    this.altProjection = const [],
    this.goal,
    this.height = 220,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      child: CustomPaint(
        size: Size.infinite,
        painter: _Painter(
          raw: raw,
          trend: trend,
          projection: projection,
          altProjection: altProjection,
          goal: goal,
          line: scheme.primary,
          alt: dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
          dots: scheme.onSurface.withValues(alpha: 0.35),
          grid: scheme.onSurface.withValues(alpha: 0.08),
          label: scheme.onSurface.withValues(alpha: 0.55),
          goalColor: AppColors.good,
        ),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  final List<ChartPoint> raw, trend, projection, altProjection;
  final double? goal;
  final Color line, alt, dots, grid, label, goalColor;

  _Painter({
    required this.raw,
    required this.trend,
    required this.projection,
    required this.altProjection,
    required this.goal,
    required this.line,
    required this.alt,
    required this.dots,
    required this.grid,
    required this.label,
    required this.goalColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...raw, ...trend, ...projection, ...altProjection];
    if (all.isEmpty) return;
    const left = 36.0, bottom = 22.0, top = 8.0, right = 8.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;

    var minX = all.first.day, maxX = all.first.day;
    var minY = all.first.value, maxY = all.first.value;
    for (final p in all) {
      if (p.day.isBefore(minX)) minX = p.day;
      if (p.day.isAfter(maxX)) maxX = p.day;
      minY = math.min(minY, p.value);
      maxY = math.max(maxY, p.value);
    }
    if (goal != null) {
      minY = math.min(minY, goal!);
      maxY = math.max(maxY, goal!);
    }
    final padY = math.max(1.0, (maxY - minY) * 0.1);
    minY = (minY - padY).floorToDouble();
    maxY = (maxY + padY).ceilToDouble();
    final spanX = math.max(1, maxX.difference(minX).inDays).toDouble();

    double x(DateTime d) => left + d.difference(minX).inDays / spanX * w;
    double y(double v) => top + (maxY - v) / (maxY - minY) * h;

    // Grid + Y labels.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    const steps = 4;
    for (var i = 0; i <= steps; i++) {
      final v = minY + (maxY - minY) * i / steps;
      final yy = y(v);
      canvas.drawLine(
        Offset(left, yy),
        Offset(size.width - right, yy),
        gridPaint,
      );
      _text(canvas, v.toStringAsFixed(0), Offset(0, yy - 7), label, 11);
    }
    // X labels: first and last date.
    final fmt = DateFormat('d MMM');
    _text(canvas, fmt.format(minX), Offset(left, size.height - 16), label, 11);
    final lastLabel = fmt.format(maxX);
    _text(
      canvas,
      lastLabel,
      Offset(size.width - right - lastLabel.length * 6.2, size.height - 16),
      label,
      11,
    );

    if (goal != null) {
      final gy = y(goal!);
      _dashed(
        canvas,
        [Offset(left, gy), Offset(size.width - right, gy)],
        Paint()
          ..color = goalColor.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _text(
        canvas,
        'Hedef',
        Offset(size.width - right - 38, gy - 16),
        goalColor,
        11,
      );
    }

    final dotPaint = Paint()..color = dots;
    for (final p in raw) {
      canvas.drawCircle(Offset(x(p.day), y(p.value)), 3, dotPaint);
    }

    Paint stroke(Color c, double wdt) => Paint()
      ..color = c
      ..strokeWidth = wdt
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (trend.length > 1) {
      final path = Path()..moveTo(x(trend.first.day), y(trend.first.value));
      for (final p in trend.skip(1)) {
        path.lineTo(x(p.day), y(p.value));
      }
      canvas.drawPath(path, stroke(line, 3));
    } else if (trend.length == 1) {
      canvas.drawCircle(
        Offset(x(trend.first.day), y(trend.first.value)),
        4,
        Paint()..color = line,
      );
    }
    if (altProjection.length > 1) {
      _dashed(
        canvas,
        altProjection.map((p) => Offset(x(p.day), y(p.value))).toList(),
        stroke(alt, 2.5),
      );
    }
    if (projection.length > 1) {
      _dashed(
        canvas,
        projection.map((p) => Offset(x(p.day), y(p.value))).toList(),
        stroke(line, 2.5),
      );
    }
  }

  void _dashed(Canvas canvas, List<Offset> pts, Paint paint) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
        d += 12;
      }
    }
  }

  void _text(Canvas canvas, String s, Offset at, Color c, double size) {
    final pb = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: size))
      ..pushStyle(ui.TextStyle(color: c))
      ..addText(s);
    final p = pb.build()..layout(const ui.ParagraphConstraints(width: 80));
    canvas.drawParagraph(p, at);
  }

  @override
  bool shouldRepaint(covariant _Painter old) => true;
}

/// Ring showing progress (0–1) with a label in the middle.
class ProgressRing extends StatelessWidget {
  final double value;
  final Widget center;
  final double size;
  final Color? color;
  const ProgressRing({
    super.key,
    required this.value,
    required this.center,
    this.size = 120,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value.clamp(0, 1),
              strokeWidth: 10,
              strokeCap: StrokeCap.round,
              color: color ?? scheme.primary,
              backgroundColor: scheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
          center,
        ],
      ),
    );
  }
}
