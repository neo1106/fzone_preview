import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/notifications_hub.dart';
import 'kit.dart';
import 'backdrop.dart';
import 'responsive.dart';

const ink = Color(0xFF0F172A);
const cyan = Color(0xFF06B6D4);
const violet = Color(0xFF7C3AED);
const amber = Color(0xFFF59E0B);
const emerald = Color(0xFF10B981);
const rose = Color(0xFFF43F5E);

String greeting() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

/// Capsule badge used as a link (e.g. "Lihat semua"). [onDark] is for blue/gradient backgrounds.
class PillLink extends StatelessWidget {
  const PillLink(this.label, {super.key, required this.onTap, this.onDark = false, this.icon = Icons.arrow_forward_rounded});
  final String label;
  final VoidCallback onTap;
  final bool onDark;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : brand;
    return Material(
      color: onDark ? Colors.white.withValues(alpha: .18) : brand.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w800)),
            if (icon != null) ...[const SizedBox(width: 5), Icon(icon, size: 14, color: fg)],
          ]),
        ),
      ),
    );
  }
}

/// Soft tinted square holding an icon.
class IconChip extends StatelessWidget {
  const IconChip(this.icon, {super.key, this.color = brand, this.size = 44, this.filled = false});
  final IconData icon;
  final Color color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    height: size,
    width: size,
    decoration: BoxDecoration(
      gradient: filled ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, color.withValues(alpha: .7)]) : null,
      color: filled ? null : color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(size * .34),
    ),
    child: Icon(icon, color: filled ? Colors.white : color, size: size * .5),
  );
}

/// Large gradient card with decorative circles; the base of both dashboards.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.colors = const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)], this.onTap});
  final Widget child;
  final List<Color> colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      borderRadius: BorderRadius.circular(28),
      boxShadow: [BoxShadow(color: colors[1].withValues(alpha: .35), blurRadius: 28, offset: const Offset(0, 14))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(children: [
        Positioned(right: -40, top: -50, child: _Blob(160, .10)),
        Positioned(right: 40, bottom: -70, child: _Blob(130, .07)),
        Positioned(left: -50, bottom: -60, child: _Blob(120, .06)),
        Material(
          color: Colors.transparent,
          child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(22), child: child)),
        ),
      ]),
    ),
  );
}

class _Blob extends StatelessWidget {
  const _Blob(this.size, this.alpha);
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    height: size,
    width: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
  );
}

/// Pill-shaped label for use on dark/gradient backgrounds.
class GlassPill extends StatelessWidget {
  const GlassPill(this.text, {super.key, this.icon, this.iconAsset});
  final String text;
  final IconData? icon;

  /// Image asset shown instead of [icon] (e.g. a custom star for featured packages).
  final String? iconAsset;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (iconAsset != null)
        Padding(padding: const EdgeInsets.only(right: 5), child: Image.asset(iconAsset!, width: 13, height: 13))
      else if (icon != null) ...[Icon(icon, size: 13, color: Colors.white), const SizedBox(width: 5)],
      Text(text, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
    ]),
  );
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, required this.icon, required this.onTap, this.solid = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool solid;

  @override
  Widget build(BuildContext context) => Material(
    color: solid ? Colors.white : Colors.white.withValues(alpha: .18),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: solid ? brand : Colors.white),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(color: solid ? brand : Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
      ),
    ),
  );
}

/// Thin rounded progress bar for gradient backgrounds.
class SoftProgress extends StatelessWidget {
  const SoftProgress(this.value, {super.key, this.color = Colors.white, this.height = 8});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: Stack(children: [
      Container(height: height, color: color.withValues(alpha: .25)),
      FractionallySizedBox(widthFactor: value.clamp(0.0, 1.0), child: Container(height: height, color: color)),
    ]),
  );
}

/// Round progress ring with a centred label.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.child, this.size = 84, this.color = Colors.white, this.stroke = 8});
  final double value;
  final Widget child;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size,
    width: size,
    child: CustomPaint(painter: _RingPainter(value.clamp(0.0, 1.0), color, stroke), child: Center(child: child)),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.stroke);
  final double value;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final base = Paint()..color = color.withValues(alpha: .25)..style = PaintingStyle.stroke..strokeWidth = stroke;
    final arc = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = stroke..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// Stat tile with a tinted icon and a big number. Pass [current]/[previous] to show an up/down trend pill.
class MetricTile extends StatelessWidget {
  const MetricTile({super.key, required this.label, required this.value, required this.icon, this.color = brand, this.current, this.previous, this.trendHint});
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final num? current;
  final num? previous;

  /// Shown as the pill tooltip, e.g. "dibanding minggu lalu".
  final String? trendHint;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconChip(icon, color: color, size: 38),
        const Spacer(),
        if (current != null && previous != null) _TrendPill(current: current!, previous: previous!, hint: trendHint),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        height: 24,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1))),
      ),
      const SizedBox(height: 4),
      Text(label, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.2, color: Theme.of(context).hintColor)),
    ]),
  );
}

class _TrendPill extends StatelessWidget {
  const _TrendPill({required this.current, required this.previous, this.hint});
  final num current;
  final num previous;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final diff = current - previous;
    final up = diff > 0;
    final flat = diff == 0;
    final c = flat ? Theme.of(context).hintColor : (up ? const Color(0xFF059669) : const Color(0xFFDC2626));
    final text = flat ? 'Sama' : '${up ? '+' : '−'}${diff.abs().round()}';
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(flat ? Icons.remove_rounded : (up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded), size: 12, color: c),
        const SizedBox(width: 2),
        Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c)),
      ]),
    );
    return Tooltip(message: '${hint ?? 'dibanding periode lalu'} ($previous → $current)', child: pill);
  }
}

class QuickAction {
  const QuickAction(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class QuickGrid extends StatelessWidget {
  const QuickGrid({super.key, required this.items, this.columns = 4});
  final List<QuickAction> items;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final gap = 10.0;
    final w = (c.maxWidth - gap * (columns - 1)) / columns;
    return Wrap(spacing: gap, runSpacing: 14, children: [
      for (final q in items)
        SizedBox(
          width: w,
          child: InkWell(
            onTap: q.onTap,
            borderRadius: BorderRadius.circular(18),
            child: Column(children: [
              IconChip(q.icon, color: q.color, size: 52, filled: true),
              const SizedBox(height: 7),
              Text(q.label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.2)),
            ]),
          ),
        ),
    ]);
  });
}

/// Page header on a blue band: greeting + avatar on the home tab, a large title elsewhere.
/// Full width (it draws under the status bar); its content is limited to the page width.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.subtitle, this.home = false, this.onBack, required this.onBell, this.onChat});
  final String title;
  final String? subtitle;
  final bool home;

  /// Back arrow before the title (tabs other than Home go back to Home).
  final VoidCallback? onBack;
  final VoidCallback onBell;

  /// Staff chat button; shown only when the account may chat.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return Container(
      color: brand,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 14),
              child: Row(children: [
                if (onBack != null && !home) ...[
                  IconButton(
                    onPressed: onBack,
                    tooltip: 'Kembali',
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .18), foregroundColor: Colors.white),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 12),
                ],
                if (home) ...[
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Avatar(name: s.name, photo: s.user['photo'] ?? s.user['photo_url'], size: 44),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (home) Text(subtitle ?? greeting(), style: const TextStyle(fontSize: 12.5, color: Colors.white70, fontWeight: FontWeight.w600)),
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: home ? 19 : 24, fontWeight: FontWeight.w900, letterSpacing: -.4, color: Colors.white)),
                  ]),
                ),
                if (onChat != null)
                  ValueListenableBuilder<bool>(
                    valueListenable: NotificationsHub.instance.chatAvailable,
                    builder: (context, available, _) => !available
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: _CountButton(count: NotificationsHub.instance.chatUnread, icon: Icons.chat_bubble_outline_rounded, label: 'Pesan', onTap: onChat!),
                          ),
                  ),
                _CountButton(count: NotificationsHub.instance.unread, icon: Icons.notifications_none_rounded, label: 'Notifikasi', onTap: onBell),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round button on the blue header with a badge for unread items.
class _CountButton extends StatelessWidget {
  const _CountButton({required this.count, required this.icon, required this.label, required this.onTap});
  final ValueListenable<int> count;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: count,
    builder: (context, unread, _) => Stack(clipBehavior: Clip.none, children: [
      IconButton.filledTonal(
        onPressed: onTap,
        tooltip: unread > 0 ? '$unread ${label.toLowerCase()} baru' : label,
        style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .18), foregroundColor: Colors.white),
        icon: Icon(icon),
      ),
      if (unread > 0)
        Positioned(
          right: 2,
          top: 2,
          child: Container(
            constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: rose, borderRadius: BorderRadius.circular(99), border: Border.all(color: brand, width: 2)),
            child: Text(unread > 99 ? '99+' : '$unread', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900, height: 1.1)),
          ),
        ),
    ]),
  );
}

/// Floating, rounded bottom navigation.
class FloatingNav extends StatelessWidget {
  const FloatingNav({super.key, required this.index, required this.onSelect, required this.items});
  final int index;
  final ValueChanged<int> onSelect;
  final List<NavItem> items;

  static const double _barHeight = 68;
  static const double _barRadius = 26;
  static const double _fabDiameter = 56;
  static const double _notchMargin = 6;

  /// How far the FAB pokes above the bar's top edge — the rest of it sinks into the bar, and
  /// the notch moves down to match so the hole still frames the button.
  static const double _fabRise = 18;

  Widget _tab(BuildContext context, int i) {
    return Expanded(
      child: InkWell(
        onTap: () => onSelect(i),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
          decoration: BoxDecoration(
            color: i == index ? brand.withValues(alpha: .12) : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i == index ? items[i].activeIcon : items[i].icon, size: 23, color: i == index ? brand : Theme.of(context).hintColor),
            const SizedBox(height: 2),
            Text(items[i].label, style: TextStyle(fontSize: 10.5, fontWeight: i == index ? FontWeight.w900 : FontWeight.w600, color: i == index ? brand : Theme.of(context).hintColor)),
          ]),
        ),
      ),
    );
  }

  Widget _actionCircle(NavItem item) => Expanded(
    child: Center(
      child: GestureDetector(
        onTap: item.onAction,
        child: Tooltip(
          message: item.label,
          child: Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [brand, cyan]),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: brand.withValues(alpha: .4), blurRadius: 14, offset: const Offset(0, 6))],
            ),
            child: Icon(item.icon, color: Colors.white, size: 26),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final barColor = dark ? const Color(0xFF111A2E) : Colors.white;
    final shadow = [BoxShadow(color: ink.withValues(alpha: dark ? .5 : .12), blurRadius: 12, spreadRadius: -2, offset: const Offset(0, 4))];
    final fabIndex = items.indexWhere((it) => it.fab);

    if (fabIndex == -1) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            height: _barHeight,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(_barRadius),
              border: dark ? Border.all(color: const Color(0xFF1E2A44)) : null,
              boxShadow: shadow,
            ),
            child: Row(children: [
              for (var i = 0; i < items.length; i++)
                if (items[i].onAction != null) _actionCircle(items[i]) else _tab(context, i),
            ]),
          ),
        ),
      );
    }

    final fabItem = items[fabIndex];
    const fabRadius = _fabDiameter / 2;
    // The FAB's centre sinks below the bar's top edge by however much less than a full radius
    // it's allowed to rise, so a smaller rise pushes it further down into the bar.
    const notchCenterY = fabRadius - _fabRise;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          height: _barHeight + _fabRise,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / items.length;
              final centerX = slot * (fabIndex + 0.5);
              final notchRadius = fabRadius + _notchMargin;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Ambient shadow for the whole pill, independent of the notch cut-out so the
                  // blur isn't clipped away along with the bar's fill.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _barHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(_barRadius), boxShadow: shadow),
                    ),
                  ),
                  // The bar's fill and border, painted along the exact notched outline (a real
                  // hole, not a colour-matched illusion) so whatever sits behind the scaffold
                  // genuinely shows through — border included, not just the fill.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _barHeight,
                    child: CustomPaint(
                      painter: _NotchedBarPainter(
                        notchCenterX: centerX,
                        notchCenterY: notchCenterY,
                        notchRadius: notchRadius,
                        borderRadius: _barRadius,
                        color: barColor,
                        borderColor: dark ? const Color(0xFF1E2A44) : null,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _barHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(children: [
                        for (var i = 0; i < items.length; i++)
                          if (i == fabIndex)
                            const Expanded(child: SizedBox.shrink())
                          else if (items[i].onAction != null)
                            _actionCircle(items[i])
                          else
                            _tab(context, i),
                      ]),
                    ),
                  ),
                  Positioned(
                    left: centerX - fabRadius,
                    top: 0,
                    width: _fabDiameter,
                    height: _fabDiameter,
                    child: GestureDetector(
                      onTap: fabItem.onAction ?? () => onSelect(fabIndex),
                      child: Tooltip(
                        message: fabItem.label,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [brand, cyan]),
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: brand.withValues(alpha: .45), blurRadius: 16, offset: const Offset(0, 6))],
                          ),
                          child: Icon(index == fabIndex ? fabItem.activeIcon : fabItem.icon, color: Colors.white, size: 26),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Paints the bar's fill and border along a rounded rect with a real circular hole punched out
/// of it (rather than a colour-matched illusion), so content behind the bar genuinely shows
/// through the gap around a docked FAB.
class _NotchedBarPainter extends CustomPainter {
  const _NotchedBarPainter({required this.notchCenterX, required this.notchCenterY, required this.notchRadius, required this.borderRadius, required this.color, this.borderColor});
  final double notchCenterX;
  final double notchCenterY;
  final double notchRadius;
  final double borderRadius;
  final Color color;
  final Color? borderColor;

  Path _path(Size size) {
    final bar = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), Radius.circular(borderRadius)));
    final hole = Path()..addOval(Rect.fromCircle(center: Offset(notchCenterX, notchCenterY), radius: notchRadius));
    return Path.combine(PathOperation.difference, bar, hole);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(size);
    canvas.drawPath(path, Paint()..color = color);
    if (borderColor != null) {
      canvas.drawPath(path, Paint()
        ..color = borderColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }
  }

  @override
  bool shouldRepaint(covariant _NotchedBarPainter oldPainter) =>
      oldPainter.notchCenterX != notchCenterX ||
      oldPainter.notchCenterY != notchCenterY ||
      oldPainter.notchRadius != notchRadius ||
      oldPainter.borderRadius != borderRadius ||
      oldPainter.color != color ||
      oldPainter.borderColor != borderColor;
}

class NavItem {
  const NavItem(this.label, this.icon, this.activeIcon, {this.onAction, this.fab = false});
  final String label;
  final IconData icon;
  final IconData activeIcon;

  /// When set, the item is a highlighted action button (e.g. scan) instead of a tab.
  final VoidCallback? onAction;

  /// Renders as a FAB docked through a real punch-hole cut-out in the bar instead of a plain tab.
  final bool fab;
}

/// Lets pages pushed on top of a shell (quick actions, notifications, buy page) show the same
/// bottom navigation. The active shell registers itself; tapping a tab returns to it on that tab.
class AppNav {
  static List<NavItem> _items = const [];
  static int Function() _current = () => 0;
  static void Function(int) _go = (_) {};
  static bool _responsive = false;
  static bool get responsive => _responsive;

  /// [responsive]: the shell adapts to wide windows (wider content, side navigation on desktop
  /// widths), and so do the pages pushed above it.
  static void register({required List<NavItem> items, required int Function() current, required void Function(int) go, bool responsive = false}) {
    _items = items;
    _current = current;
    _go = go;
    _responsive = responsive;
  }

  static void unregister() {
    _items = const [];
    _responsive = false;
  }

  static bool useSidebar(BuildContext context) => _responsive && available && isDesktopWidth(context);

  /// Tab tapped on a page pushed above the shell: run its action, or go back to the shell on that tab.
  static void _tap(BuildContext context, int i) {
    final action = _items[i].onAction;
    if (action != null) {
      action();
      return;
    }
    _go(i);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Switches the shell to tab [index] (only meaningful for pages that live inside the shell).
  static void select(int index) => _go(index);

  static bool get available => _items.isNotEmpty;

  /// Side navigation for pushed pages on desktop-width windows.
  static Widget sideBar(BuildContext context) => SideNav(index: _current(), items: _items, onSelect: (i) => _tap(context, i));

  /// Bottom bar for a pushed page, or null when no shell is active.
  static Widget? bar(BuildContext context) {
    if (!available || useSidebar(context)) return null;
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
        child: FloatingNav(
          index: _current(),
          items: _items,
          onSelect: (i) => _tap(context, i),
        ),
      ),
    );
  }
}

/// Scaffold for pages pushed from a shell: app bar, content, and the shared floating navigation.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.body, this.actions});
  final String title;
  final Widget body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final side = AppNav.useSidebar(context);
    final content = Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: contentMaxWidth(context)), child: body));
    return Scaffold(
      extendBody: true,
      appBar: AppBar(title: Text(title), actions: actions),
      body: AppBackdrop(
        child: side
            ? Row(children: [AppNav.sideBar(context), Expanded(child: content)])
            : SafeArea(bottom: false, child: content),
      ),
      bottomNavigationBar: AppNav.bar(context),
    );
  }
}
