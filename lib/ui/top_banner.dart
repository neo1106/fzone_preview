import 'dart:async';

import 'package:flutter/material.dart';

import '../core/notifications_hub.dart';
import 'kit.dart';
import 'modern.dart';

OverlayEntry? _current;
Timer? _timer;

void dismissTopBanner() {
  _timer?.cancel();
  _current?.remove();
  _current = null;
}

/// In-app notification banner that slides down from the top (under the status bar), above everything else.
/// Tap it to act ([onTap]), swipe it up or wait a few seconds to dismiss. Only one is shown at a time.
void showTopBanner({required String title, String message = '', VoidCallback? onTap, Duration duration = const Duration(seconds: 6)}) {
  final overlay = appNavigatorKey.currentState?.overlay;
  if (overlay == null) return;
  dismissTopBanner();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _TopBanner(
      title: title,
      message: message,
      onTap: () {
        dismissTopBanner();
        onTap?.call();
      },
      onClose: dismissTopBanner,
    ),
  );
  _current = entry;
  overlay.insert(entry);
  _timer = Timer(duration, () {
    if (_current == entry) dismissTopBanner();
  });
}

class _TopBanner extends StatefulWidget {
  const _TopBanner({required this.title, required this.message, required this.onTap, required this.onClose});
  final String title;
  final String message;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280))..forward();
  late final Animation<Offset> _slide = Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: SlideTransition(
                position: _slide,
                child: Dismissible(
                  key: UniqueKey(),
                  direction: DismissDirection.up,
                  onDismissed: (_) => widget.onClose(),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onTap,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF1A2540) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: brand.withValues(alpha: .25)),
                          boxShadow: [BoxShadow(color: ink.withValues(alpha: dark ? .6 : .22), blurRadius: 26, offset: const Offset(0, 10))],
                        ),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const IconChip(Icons.notifications_active_rounded, color: brand, filled: true, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
                              if (widget.message.isNotEmpty)
                                Padding(padding: const EdgeInsets.only(top: 2), child: Text(widget.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.3, color: Theme.of(context).hintColor))),
                              const SizedBox(height: 4),
                              const Text('Ketuk untuk melihat', style: TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 11.5)),
                            ]),
                          ),
                          IconButton(visualDensity: VisualDensity.compact, onPressed: widget.onClose, icon: const Icon(Icons.close_rounded, size: 20)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
