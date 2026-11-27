import 'dart:math';
import 'package:flutter/material.dart';
import 'theme.dart';

/// Grouped vertical bars. Each series is a list of values aligned with [labels].
class BarsChart extends StatelessWidget {
  final List<String> labels;
  final List<List<double>> series;
  final List<Color> colors;
  final double height;
  const BarsChart({super.key, required this.labels, required this.series, required this.colors, this.height = 190});
  @override
  Widget build(BuildContext c) => SizedBox(
        height: height,
        child: CustomPaint(painter: _BarsPainter(labels, series, colors), size: Size.infinite),
      );
}

String shortNum(double v) {
  final a = v.abs();
  if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M';
  if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(a >= 1e4 ? 0 : 1)}k';
  return v.toStringAsFixed(0);
}

class _BarsPainter extends CustomPainter {
  final List<String> labels;
  final List<List<double>> series;
  final List<Color> colors;
  _BarsPainter(this.labels, this.series, this.colors);

  void _text(Canvas c, String t, Offset o, {Color col = C.sub, double size = 10, bool center = true}) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: col, fontSize: size)), textDirection: TextDirection.ltr)..layout();
    c.save();
    tp.paint(c, center ? Offset(o.dx - tp.width / 2, o.dy) : o);
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0, bottom = 28.0, top = 6.0;
    final w = size.width - left, h = size.height - bottom - top;
    var maxV = 0.0;
    for (final s in series) { for (final v in s) { maxV = max(maxV, v); } }
    if (maxV <= 0) maxV = 1;
    final grid = Paint()..color = C.sub.withOpacity(0.18)..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + h - h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      _text(canvas, shortNum(maxV * i / 4), Offset(0, y - 6), center: false);
    }
    final n = labels.length;
    if (n == 0) return;
    final group = w / n;
    final bw = min(26.0, group * 0.7 / series.length);
    final step = max(1, (n / 7).ceil());
    for (var i = 0; i < n; i++) {
      final gx = left + group * i + group / 2;
      for (var s = 0; s < series.length; s++) {
        final v = series[s][i];
        final bh = h * v / maxV;
        final x = gx - bw * series.length / 2 + bw * s;
        final r = RRect.fromRectAndCorners(Rect.fromLTWH(x + 1, top + h - bh, bw - 2, bh), topLeft: const Radius.circular(4), topRight: const Radius.circular(4));
        canvas.drawRRect(r, Paint()..color = colors[s % colors.length]);
      }
      if (i % step == 0) {
        var l = labels[i];
        if (l.length > 8) l = l.substring(l.length - 5);
        _text(canvas, l, Offset(gx, top + h + 6));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter o) => true;
}

/// Horizontal bars with a label and value on each row.
class HBars extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final Color color;
  const HBars({super.key, required this.labels, required this.values, required this.color});
  @override
  Widget build(BuildContext c) {
    var maxV = 0.0;
    for (final v in values) { maxV = max(maxV, v); }
    if (maxV <= 0) maxV = 1;
    return Column(children: [
      for (var i = 0; i < labels.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 92, child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.sub))),
            Expanded(
              child: LayoutBuilder(builder: (_, bc) => Stack(children: [
                Container(height: 16, decoration: BoxDecoration(color: C.sub.withOpacity(0.12), borderRadius: BorderRadius.circular(8))),
                AnimatedContainer(duration: const Duration(milliseconds: 500), height: 16, width: bc.maxWidth * values[i] / maxV, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8))),
              ])),
            ),
            SizedBox(width: 56, child: Text(shortNum(values[i]), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          ]),
        ),
    ]);
  }
}

class Legend extends StatelessWidget {
  final List<String> names;
  final List<Color> colors;
  const Legend(this.names, this.colors, {super.key});
  @override
  Widget build(BuildContext c) => Wrap(spacing: 14, children: [
        for (var i = 0; i < names.length; i++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Text(names[i], style: const TextStyle(fontSize: 12, color: C.sub)),
          ]),
      ]);
}
