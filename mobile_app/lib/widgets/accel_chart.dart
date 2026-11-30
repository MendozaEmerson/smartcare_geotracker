import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/accel_sample.dart';

/// Gráfica en tiempo real de |a| (en g) con las líneas de umbral del
/// detector. Dibujada con CustomPainter (sin librerías externas).
class AccelChart extends StatelessWidget {
  const AccelChart({
    super.key,
    required this.magnitudes,
    required this.freeFallG,
    required this.impactG,
    this.height = 160,
  });

  /// Valores en m/s².
  final List<double> magnitudes;
  final double freeFallG;
  final double impactG;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Gráfica de aceleración total en tiempo real',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _ChartPainter(
            values: magnitudes,
            freeFallG: freeFallG,
            impactG: impactG,
            line: cs.primary,
            grid: cs.outlineVariant,
            text: cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.values,
    required this.freeFallG,
    required this.impactG,
    required this.line,
    required this.grid,
    required this.text,
  });

  final List<double> values;
  final double freeFallG, impactG;
  final Color line, grid, text;

  @override
  void paint(Canvas canvas, Size size) {
    final maxG = math.max(impactG + 1, 4.0);
    double yOf(double g) => size.height - (g / maxG) * size.height;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var g = 0; g <= maxG; g++) {
      canvas.drawLine(Offset(0, yOf(g.toDouble())),
          Offset(size.width, yOf(g.toDouble())), gridPaint);
      _label(canvas, '${g}g', Offset(2, yOf(g.toDouble()) - 14), text);
    }
    _threshold(canvas, size, yOf(impactG), Colors.red, 'impacto ${impactG}g');
    _threshold(canvas, size, yOf(freeFallG), Colors.orange, 'caída libre ${freeFallG}g');

    if (values.length < 2) return;
    final dx = size.width / 299;
    final path = Path();
    final start = 300 - values.length;
    for (var i = 0; i < values.length; i++) {
      final g = (values[i] / AccelSample.standardGravity).clamp(0.0, maxG);
      final p = Offset((start + i) * dx, yOf(g));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  void _threshold(Canvas c, Size s, double y, Color color, String label) {
    c.drawLine(
        Offset(0, y),
        Offset(s.width, y),
        Paint()
          ..color = color.withValues(alpha: 0.8)
          ..strokeWidth = 1.5);
    _label(c, label, Offset(s.width - 110, y - 14), color);
  }

  void _label(Canvas c, String t, Offset o, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontSize: 10, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => true;
}
