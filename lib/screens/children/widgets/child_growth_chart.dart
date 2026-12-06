import 'dart:math' as math;

import 'package:capstone_app/models/analysis_history.dart';
import 'package:flutter/material.dart';

class ChildGrowthChart extends StatelessWidget {
  final List<AnalysisHistory> measurements;

  const ChildGrowthChart({super.key, required this.measurements});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label:
          'Grafik tren Z-Score tinggi badan menurut usia, '
          '${measurements.length} pengukuran',
      child: SizedBox(
        height: 250,
        width: double.infinity,
        child: CustomPaint(
          painter: _ChildGrowthChartPainter(
            measurements: measurements,
            axisColor: theme.colorScheme.onSurfaceVariant,
            gridColor: theme.colorScheme.outlineVariant,
            lineColor: theme.colorScheme.primary,
            warningColor: theme.colorScheme.error,
          ),
        ),
      ),
    );
  }
}

class _ChildGrowthChartPainter extends CustomPainter {
  final List<AnalysisHistory> measurements;
  final Color axisColor;
  final Color gridColor;
  final Color lineColor;
  final Color warningColor;

  const _ChildGrowthChartPainter({
    required this.measurements,
    required this.axisColor,
    required this.gridColor,
    required this.lineColor,
    required this.warningColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 38.0;
    const right = 10.0;
    const top = 14.0;
    const bottom = 32.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final axisTextStyle = TextStyle(
      color: axisColor,
      fontSize: 11,
      fontWeight: FontWeight.w400,
    );

    for (final zScore in [-3.0, -2.0, 0.0, 2.0, 3.0]) {
      final y = _toY(zScore, plot);
      final isBoundary = zScore.abs() == 2 || zScore.abs() == 3;
      final referencePaint = Paint()
        ..color = isBoundary ? warningColor.withValues(alpha: 0.65) : gridColor
        ..strokeWidth = isBoundary ? 1.2 : 0.8;
      if (isBoundary) {
        _drawDashedLine(
          canvas,
          Offset(plot.left, y),
          Offset(plot.right, y),
          referencePaint,
        );
      } else {
        canvas.drawLine(
          Offset(plot.left, y),
          Offset(plot.right, y),
          referencePaint,
        );
      }
      _drawLabel(
        canvas,
        zScore == 0 ? '0' : zScore.toStringAsFixed(0),
        Offset(0, y - 7),
        axisTextStyle,
        width: left - 6,
        align: TextAlign.right,
      );
    }

    for (final age in [0, 30, 60]) {
      final x = _toX(age.toDouble(), plot);
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), gridPaint);
      _drawLabel(
        canvas,
        '$age',
        Offset(x - 15, plot.bottom + 8),
        axisTextStyle,
        width: 30,
        align: TextAlign.center,
      );
    }

    _drawLabel(
      canvas,
      'Usia (bulan)',
      Offset(plot.center.dx - 40, size.height - 15),
      axisTextStyle,
      width: 80,
      align: TextAlign.center,
    );

    if (measurements.isEmpty) return;
    final ordered = [...measurements]
      ..sort((a, b) => a.ageInMonth.compareTo(b.ageInMonth));
    final path = Path();
    for (var index = 0; index < ordered.length; index++) {
      final measurement = ordered[index];
      final point = Offset(
        _toX(measurement.ageInMonth.toDouble(), plot),
        _toY(measurement.zScore, plot),
      );
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    for (final measurement in ordered) {
      final point = Offset(
        _toX(measurement.ageInMonth.toDouble(), plot),
        _toY(measurement.zScore, plot),
      );
      canvas.drawCircle(
        point,
        5,
        Paint()..color = themeColorForPoint(measurement),
      );
      canvas.drawCircle(
        point,
        5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  Color themeColorForPoint(AnalysisHistory measurement) {
    if (measurement.zScore < -2 || measurement.zScore > 2) {
      return warningColor;
    }
    return lineColor;
  }

  double _toX(double age, Rect plot) {
    return plot.left + (age.clamp(0, 60) / 60) * plot.width;
  }

  double _toY(double zScore, Rect plot) {
    return plot.bottom - ((zScore.clamp(-4, 4) + 4) / 8) * plot.height;
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    required double width,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: width);
    painter.paint(canvas, offset);
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    final distance = (end - start).distance;
    const dashLength = 5.0;
    const gapLength = 4.0;
    final direction = (end - start) / distance;
    var distanceDrawn = 0.0;
    while (distanceDrawn < distance) {
      final dashEnd = math.min(distanceDrawn + dashLength, distance);
      canvas.drawLine(
        start + direction * distanceDrawn,
        start + direction * dashEnd,
        paint,
      );
      distanceDrawn += dashLength + gapLength;
    }
  }

  @override
  bool shouldRepaint(covariant _ChildGrowthChartPainter oldDelegate) {
    return oldDelegate.measurements != measurements ||
        oldDelegate.axisColor != axisColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.warningColor != warningColor;
  }
}
