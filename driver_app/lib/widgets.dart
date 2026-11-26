import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'theme.dart';

class Ring extends StatelessWidget {
  final double value;
  final String label;
  final double size;
  const Ring(this.value, this.label, {super.key, this.size = 84});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => SizedBox(
          width: size, height: size,
          child: CustomPaint(
            painter: _RingPainter(v),
            child: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double v;
  _RingPainter(this.v);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(6, 6, s.width - 12, s.height - 12);
    final bg = Paint()..color = C.line..style = PaintingStyle.stroke..strokeWidth = 8;
    final fg = Paint()..color = C.teal..style = PaintingStyle.stroke..strokeWidth = 8..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, 2 * pi, false, bg);
    c.drawArc(r, -pi / 2, 2 * pi * v, false, fg);
  }
  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}

class CountUp extends StatelessWidget {
  final double to;
  final String suffix;
  final TextStyle style;
  const CountUp(this.to, {super.key, this.suffix = '', this.style = const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: to),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('${v.round()}$suffix', style: style),
      );
}

class SigPad extends StatefulWidget {
  final bool auto;
  const SigPad({super.key, this.auto = false});
  @override
  State<SigPad> createState() => SigPadState();
}

class SigPadState extends State<SigPad> {
  final List<Offset?> pts = [];
  bool get signed => pts.length > 6;
  @override
  void initState() {
    super.initState();
    if (widget.auto) _play();
  }

  Future<void> _play() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    for (var i = 0; i < 70 && mounted; i++) {
      final t = i / 70.0;
      setState(() => pts.add(Offset(30 + t * 240, 55 + sin(t * 9) * 26 * (1 - t * 0.4))));
      await Future.delayed(const Duration(milliseconds: 28));
    }
  }

  @override
  Widget build(BuildContext c) => GestureDetector(
        onPanStart: (d) => setState(() => pts.add(d.localPosition)),
        onPanUpdate: (d) => setState(() => pts.add(d.localPosition)),
        onPanEnd: (_) => setState(() => pts.add(null)),
        child: Container(
          height: 130,
          decoration: BoxDecoration(color: const Color(0xFF0E1A1F), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: ClipRRect(borderRadius: BorderRadius.circular(16), child: CustomPaint(painter: _SigPainter(List.of(pts)), size: Size.infinite)),
        ),
      );
  void clear() => setState(pts.clear);

  /// Renders the signature to PNG bytes (null if empty).
  Future<Uint8List?> toPng() async {
    if (!signed) return null;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 600, 260), Paint()..color = Colors.white);
    final paint = Paint()..color = Colors.black..strokeWidth = 4..strokeCap = StrokeCap.round;
    for (var i = 0; i < pts.length - 1; i++) {
      if (pts[i] != null && pts[i + 1] != null) canvas.drawLine(pts[i]!, pts[i + 1]!, paint);
    }
    final img = await rec.endRecording().toImage(600, 260);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd?.buffer.asUint8List();
  }
}

class _SigPainter extends CustomPainter {
  final List<Offset?> p;
  _SigPainter(this.p);
  @override
  void paint(Canvas c, Size s) {
    final paint = Paint()..color = C.teal..strokeWidth = 3.2..strokeCap = StrokeCap.round;
    for (var i = 0; i < p.length - 1; i++) {
      if (p[i] != null && p[i + 1] != null) c.drawLine(p[i]!, p[i + 1]!, paint);
    }
  }
  @override
  bool shouldRepaint(_SigPainter o) => true;
}
