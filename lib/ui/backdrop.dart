import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kit.dart';
import 'modern.dart';

/// Body background of the app's pages: the page colour with a few large, soft colour glows drifting
/// very slowly behind the content (a calmer cousin of the splash background).
///
/// Each page paints its own opaque base, so pages never show through each other during a route change.
/// The motion stops when the system asks to reduce animations, and while the page is not the visible
/// route (a covered route's tickers are muted by Flutter).
class AppBackdrop extends StatefulWidget {
  const AppBackdrop({super.key, required this.child});
  final Widget child;

  /// Master switch. The test suite turns it off (see test/flutter_test_config.dart) because an endless
  /// animation would keep `pumpAndSettle` from ever settling.
  static bool animate = true;

  @override
  State<AppBackdrop> createState() => _AppBackdropState();
}

class _AppBackdropState extends State<AppBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 48));

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = !AppBackdrop.animate || MediaQuery.of(context).disableAnimations;
    if (still) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = Theme.of(context).scaffoldBackgroundColor;
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) => CustomPaint(painter: _GlowPainter(still ? .18 : _clock.value, base, dark)),
          ),
        ),
      ),
      widget.child,
    ]);
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.t, this.base, this.dark);
  final double t;
  final Color base;
  final bool dark;

  static const _tau = math.pi * 2;

  // colour, radius (share of the longer side), centre x / y, drift, cycles per loop, phase
  static const _glows = [
    (brand, .70, .15, .12, .16, 1, .00),
    (cyan, .60, .90, .30, .14, 2, .30),
    (violet, .62, .55, .92, .18, 1, .62),
    (emerald, .45, .05, .70, .12, 2, .85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final side = math.max(size.width, size.height);
    final alpha = dark ? .26 : .15;
    for (final g in _glows) {
      final a = (t * g.$6 + g.$7) * _tau;
      final c = Offset(size.width * (g.$3 + g.$5 * math.cos(a)), size.height * (g.$4 + g.$5 * math.sin(a + 1.1)));
      final r = side * g.$2 * .62;
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = RadialGradient(colors: [g.$1.withValues(alpha: alpha), g.$1.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.t != t || old.base != base || old.dark != dark;
}
