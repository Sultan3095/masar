import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF0A1216);
  static const surface = Color(0xFF111C21);
  static const card = Color(0xFF172830);
  static const line = Color(0xFF243842);
  static const teal = Color(0xFF14B8AD);
  static const tealDark = Color(0xFF0B7C76);
  static const amber = Color(0xFFF5B83D);
  static const red = Color(0xFFEF5B5B);
  static const green = Color(0xFF3DDC84);
  static const text = Color(0xFFF2F7F8);
  static const sub = Color(0xFF93A9AF);
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: C.teal, brightness: Brightness.dark).copyWith(
      surface: C.surface, primary: C.teal),
    appBarTheme: const AppBarTheme(backgroundColor: C.bg, elevation: 0, centerTitle: false),
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
  );
}

/// Route with fade + slight slide.
Route<T> softRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(c),
            child: child,
          ),
        );
      },
    );

class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
            scale: down ? 0.96 : 1,
            duration: const Duration(milliseconds: 110),
            child: widget.child),
      );
}

class BigButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color fg;
  final VoidCallback? onTap;
  final bool outlined;
  const BigButton(this.label, this.icon, this.color, {super.key, this.onTap, this.fg = const Color(0xFF04201E), this.outlined = false});
  @override
  Widget build(BuildContext c) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 58,
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : (onTap == null ? C.line : color),
            borderRadius: BorderRadius.circular(18),
            border: outlined ? Border.all(color: color, width: 1.5) : null,
          ),
          alignment: Alignment.center,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: outlined ? color : fg, size: 24),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: outlined ? color : fg, fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

class Chip2 extends StatelessWidget {
  final String text;
  final Color color;
  const Chip2(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext c) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withOpacity(0.16), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  @override
  Widget build(BuildContext c) => Container(
        padding: padding,
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.line)),
        child: child,
      );
}
