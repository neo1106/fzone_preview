import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';

/// Promotion banners managed from the admin panel (GET /member/profile/banners): a swipeable carousel that
/// advances by itself. Renders nothing while loading, on error, or when there are no active banners.
class PromoBanners extends StatefulWidget {
  const PromoBanners({super.key, this.fullWidth = false, this.emptyGap = 0, this.overlap = 0});

  /// Edge to edge (no rounded corners or shadow), taller and without page dots, for use as the page's main banner.
  final bool fullWidth;

  /// With [fullWidth]: how far the next block is drawn over the bottom of the banner. The banner keeps its text above it.
  final double overlap;

  /// Height kept when there is nothing to show, so the next block is not glued to the top bar.
  final double emptyGap;

  @override
  State<PromoBanners> createState() => _PromoBannersState();
}

class _PromoBannersState extends State<PromoBanners> {
  late final Future<List<Map<String, dynamic>>> _future = Session.instance.api
      .get('/member/profile/banners')
      .then((r) => asList(r['data']).map(asMap).toList())
      .catchError((_) => <Map<String, dynamic>>[]);
  final _page = PageController();
  Timer? _timer;
  int _index = 0;
  int _count = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _autoplay(int count) {
    if (count == _count) return;
    _count = count;
    _timer?.cancel();
    if (count < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_page.hasClients) return;
      _page.animateToPage((_index + 1) % count, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    });
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snap) {
      final banners = snap.data ?? const <Map<String, dynamic>>[];
      if (banners.isEmpty) return SizedBox(height: widget.emptyGap);
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoplay(banners.length));
      final pager = PageView.builder(
        controller: _page,
        itemCount: banners.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => _BannerCard(banners[i], onOpen: _open, fullWidth: widget.fullWidth, overlap: widget.fullWidth ? widget.overlap : 0),
      );
      if (widget.fullWidth) {
        return LayoutBuilder(builder: (context, c) {
          final height = (c.maxWidth * .75).clamp(230.0, 340.0);
          // Takes less room than it paints, so the following block overlaps its lower edge.
          return SizedBox(
            height: height - widget.overlap,
            child: OverflowBox(alignment: Alignment.topCenter, minHeight: height, maxHeight: height, child: pager),
          );
        });
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(children: [
          AspectRatio(aspectRatio: 16 / 8, child: pager),
          if (banners.length > 1) ...[
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < banners.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: i == _index ? brand : Theme.of(context).hintColor.withValues(alpha: .35), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ],
        ]),
      );
    },
  );
}

const _textShadow = [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 1))];

class _BannerCard extends StatelessWidget {
  const _BannerCard(this.b, {required this.onOpen, required this.fullWidth, required this.overlap});
  final bool fullWidth;
  final double overlap;
  final Map<String, dynamic> b;
  final Future<void> Function(String url) onOpen;

  @override
  Widget build(BuildContext context) {
    final image = resolveImage(b['image']);
    final title = str(b['title']), subtitle = str(b['subtitle']);
    final cta = str(b['call_to_action_text']), url = str(b['call_to_action_url']);
    final tappable = url.startsWith('http');
    final picture = DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B1B4D), brand, Color(0xFF06B6D4)])),
      child: Stack(fit: StackFit.expand, children: [
        if (image != null) Image.network(image, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        // Readability scrim for the text over any photo.
        const DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)])),
        ),
      ]),
    );
    final words = Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, fullWidth ? overlap + 18 : 16),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (title.isNotEmpty)
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.15, letterSpacing: -.3, shadows: _textShadow)),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w600, shadows: _textShadow)),
                  ],
                  if (cta.isNotEmpty && tappable) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                      child: Text(cta, style: const TextStyle(color: Color(0xFF0B1B4D), fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                  ],
                ]),
              );
    void tap() => onOpen(url);

    // Main banner: no frame; its lower part fades out so it blends with whatever the page background is.
    if (fullWidth) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tappable ? tap : null,
        child: Stack(fit: StackFit.expand, children: [
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black, Colors.black, Color(0x99000000), Colors.transparent],
              stops: [0, .55, .76, 1],
            ).createShader(rect),
            child: picture,
          ),
          words,
        ]),
      );
    }
    final radius = BorderRadius.circular(24);
    return Container(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: [BoxShadow(color: brand.withValues(alpha: .25), blurRadius: 22, offset: const Offset(0, 10))]),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(fit: StackFit.expand, children: [
          picture,
          Material(color: Colors.transparent, child: InkWell(onTap: tappable ? tap : null, child: words)),
        ]),
      ),
    );
  }
}

