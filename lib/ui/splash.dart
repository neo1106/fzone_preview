import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Opening screen: the logo and name on a navy gradient with a dot spinner.
/// Shown while the session is restored.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.message, this.errorTitle, this.errorDetail, this.onRetry});

  /// Progress text under the spinner (e.g. "Memeriksa koneksi internet…").
  final String? message;

  /// When set, the spinner is replaced by this error and a retry button.
  final String? errorTitle;
  final String? errorDetail;
  final VoidCallback? onRetry;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  // Drives the spinner.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/flexzone_mark.png'), context);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF081431),
    // The launch screens of Android, iOS, and the web page use the same gradient and place the brand at the same spot.
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0E2766), Color(0xFF081431), Color(0xFF050C1F)], stops: [0, .55, 1]),
      ),
      child: SizedBox.expand(
        child: Stack(children: [
          const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              BrandMark(size: 112),
              SizedBox(height: 20),
              BrandWordmark(fontSize: 34),
            ]),
          ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 48,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: widget.errorTitle != null ? _error() : _progress(),
          ),
        ),
        ]),
      ),
    ),
  );

  Widget _progress() => Column(key: const ValueKey('progress'), mainAxisSize: MainAxisSize.min, children: [
    RepaintBoundary(
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) => CustomPaint(size: const Size(40, 40), painter: _DotSpinnerPainter(_clock.value * 24)),
      ),
    ),
    if (widget.message != null) ...[
      const SizedBox(height: 14),
      Text(widget.message!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
    ],
  ]);

  Widget _error() => Column(key: const ValueKey('error'), mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 34),
    const SizedBox(height: 10),
    Text(widget.errorTitle!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
    if (widget.errorDetail != null) ...[
      const SizedBox(height: 4),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Text(widget.errorDetail!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35)),
      ),
    ],
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: widget.onRetry,
      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF1D4ED8), minimumSize: const Size(0, 44)),
      icon: const Icon(Icons.refresh_rounded, size: 20),
      label: const Text('Coba lagi'),
    ),
  ]);
}

/// The Flex Zone Gym symbol on a white tile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(size * .26),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: size * .25, offset: Offset(0, size * .1))],
    ),
    child: Image.asset('assets/flexzone_mark.png', fit: BoxFit.contain, semanticLabel: 'Logo Flex Zone Gym'),
  );
}

/// "FLEXZONE": upright and heavy, with ZONE in the brand yellow.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 32});
  final double fontSize;

  static const yellow = Color(0xFFFAC400);

  @override
  Widget build(BuildContext context) => Text.rich(
    const TextSpan(children: [TextSpan(text: 'FLEX'), TextSpan(text: 'ZONE', style: TextStyle(color: yellow))]),
    textAlign: TextAlign.center,
    style: TextStyle(color: Colors.white, fontSize: fontSize, fontWeight: FontWeight.w900, letterSpacing: 2),
  );
}

/// Windows-style spinner: five dots chase each other round a circle, speeding up through the
/// bottom and slowing at the top. [seconds] is elapsed time.
class _DotSpinnerPainter extends CustomPainter {
  _DotSpinnerPainter(this.seconds);
  final double seconds;

  static const _cycle = 2.0; // seconds for one lap
  static const _dots = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 4;
    final paint = Paint()..color = Colors.white;
    for (var i = 0; i < _dots; i++) {
      // Each dot trails the previous one a little; ease so they bunch up and spread out.
      final local = ((seconds - i * .12) / _cycle) % 1.0;
      final p = local < 0 ? local + 1 : local;
      final eased = Curves.easeInOut.transform(p);
      final angle = -math.pi / 2 + eased * math.pi * 2;
      // Fade each dot in and out so they appear to emerge from, and return to, the top.
      final visible = math.sin(p * math.pi).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: visible);
      canvas.drawCircle(c + Offset(math.cos(angle), math.sin(angle)) * radius, 3.2 - i * .25, paint);
    }
  }

  @override
  bool shouldRepaint(_DotSpinnerPainter old) => old.seconds != seconds;
}
