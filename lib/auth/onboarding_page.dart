import 'package:flutter/material.dart';

import '../ui/splash.dart';
import 'auth_style.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const _slides = [
  _Slide(Icons.qr_code_2_rounded, 'Check-in tanpa antre', 'Tunjukkan QR di ponsel Anda ke petugas atau scanner untuk masuk gym, kelas, dan sesi latihan.'),
  _Slide(Icons.event_available_rounded, 'Booking kelas mudah', 'Lihat jadwal yoga, pilates, dan kelas lainnya, lalu pesan tempat Anda hanya dengan beberapa ketukan.'),
  _Slide(Icons.sports_gymnastics, 'Latihan bersama trainer', 'Atur sesi private training, pantau program latihan, dan lihat perkembangan tubuh Anda dari waktu ke waktu.'),
  _Slide(Icons.card_membership_rounded, 'Membership di genggaman', 'Beli dan perpanjang paket, cek masa aktif, dan terima pengingat serta notifikasi langsung di aplikasi.'),
];

/// Introduction shown to visitors who are not signed in. [onDone] runs on "Lewati" or on the last page's button.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  bool get _last => _page == _slides.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_last) {
      widget.onDone();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: authNavy,
    body: Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: GymBackdrop())),
      SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 20, 0),
                child: Row(children: [
                  const BrandMark(size: 40),
                  const SizedBox(width: 10),
                  // Shrinks on very narrow screens instead of pushing "Lewati" off the edge.
                  const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: BrandWordmark(fontSize: 18))),
                  AnimatedOpacity(
                    opacity: _last ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: OutlinedButton.icon(
                      onPressed: _last ? null : widget.onDone,
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('Lewati', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: .12),
                        side: BorderSide(color: Colors.white.withValues(alpha: .28)),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => _SlideView(_slides[i], number: i + 1),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
                child: Row(children: [
                  for (var i = 0; i < _slides.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _controller.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(0, 10, i == _slides.length - 1 ? 0 : 6, 10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: 4,
                            decoration: BoxDecoration(color: i <= _page ? BrandWordmark.yellow : Colors.white24, borderRadius: BorderRadius.circular(99)),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: FilledButton(
                  onPressed: _next,
                  style: authButtonStyle,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(_last ? 'MULAI' : 'LANJUT', key: ValueKey(_last), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 2)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    ]),
  );
}

class _SlideView extends StatelessWidget {
  const _SlideView(this.s, {required this.number});
  final _Slide s;
  final int number;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final compact = c.maxHeight < 420; // short windows (landscape phones)
    final art = compact ? 150.0 : 240.0;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: c.maxHeight),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: _Art(s.icon, size: art)),
          SizedBox(height: compact ? 4 : 8),
          Text('${number.toString().padLeft(2, '0')} / ${_slides.length.toString().padLeft(2, '0')}', style: const TextStyle(color: BrandWordmark.yellow, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2)),
          const SizedBox(height: 10),
          Text(s.title, style: TextStyle(color: Colors.white, fontSize: compact ? 24 : 30, fontWeight: FontWeight.w900, letterSpacing: -.6, height: 1.12)),
          const SizedBox(height: 12),
          Text(s.body, style: const TextStyle(color: Colors.white70, fontSize: 14.5, height: 1.5, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
        ]),
      ),
    );
  });
}

/// The slide's icon on a white tile, in front of two slanted bars shaped like the strokes of the logo.
class _Art extends StatelessWidget {
  const _Art(this.icon, {required this.size});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.15,
    // Only a little taller than the tile, so the text below sits close to the artwork.
    height: size * .72,
    child: Stack(alignment: Alignment.center, children: [
      const Positioned.fill(child: CustomPaint(painter: _ArtBars())),
      Container(
        width: size * .56,
        height: size * .56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * .13),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 30, offset: const Offset(0, 16))],
        ),
        child: Icon(icon, color: authBlue, size: size * .3),
      ),
    ]),
  );
}

class _ArtBars extends CustomPainter {
  const _ArtBars();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void bar(double x, double top, double width, double height, Color color) {
      final lean = height * .55;
      canvas.drawPath(
        Path()
          ..moveTo(x + lean, top)
          ..lineTo(x + lean + width, top)
          ..lineTo(x + width, top + height)
          ..lineTo(x, top + height)
          ..close(),
        Paint()..color = color,
      );
    }

    bar(w * .12, 0, w * .36, h, authBlue.withValues(alpha: .85));
    bar(w * .52, h * .16, w * .10, h * .84, BrandWordmark.yellow);
  }

  @override
  bool shouldRepaint(_ArtBars oldDelegate) => false;
}
