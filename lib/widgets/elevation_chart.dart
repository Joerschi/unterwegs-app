import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';

/// Einfaches Höhenprofil (Distanz → Höhe).
class ElevationChart extends StatelessWidget {
  final List<TrackPoint> points;
  const ElevationChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return const SizedBox.shrink();
    final xs = <double>[0];
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      xs.add(xs.last +
          (b.newSegment ? 0 : haversine(a.lat, a.lon, b.lat, b.lon)));
    }
    return SizedBox(
      height: 150,
      child: CustomPaint(
        size: Size.infinite,
        painter: _Painter(
          xs,
          points.map((p) => p.ele).toList(),
          Theme.of(context).colorScheme.primary,
          Theme.of(context).textTheme.bodySmall?.color ?? Colors.black54,
        ),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  final List<double> xs, ys;
  final Color color, textColor;
  _Painter(this.xs, this.ys, this.color, this.textColor);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 44.0, bottom = 18.0, top = 6.0;
    final w = size.width - left, h = size.height - bottom - top;
    final maxX = math.max(xs.last, 1.0);
    var minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    if (maxY - minY < 50) {
      final mid = (maxY + minY) / 2;
      minY = mid - 25;
      maxY = mid + 25;
    }
    Offset pt(int i) => Offset(left + xs[i] / maxX * w,
        top + h - (ys[i] - minY) / (maxY - minY) * h);

    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < xs.length; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(left + w, top + h)
      ..lineTo(left, top + h)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);

    final axis = Paint()
      ..color = textColor.withValues(alpha: 0.3)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(left, top + h), Offset(left + w, top + h), axis);

    void label(String s, Offset o, {bool right = false}) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: 11, color: textColor)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, right ? o - Offset(tp.width, 0) : o);
    }

    label('${maxY.round()} m', Offset(left - 4, top - 2), right: true);
    label('${minY.round()} m', Offset(left - 4, top + h - 12), right: true);
    label('0', Offset(left, top + h + 3));
    label('${(maxX / 1000).toStringAsFixed(1)} km', Offset(left + w, top + h + 3),
        right: true);
  }

  @override
  bool shouldRepaint(covariant _Painter old) =>
      true;
}
