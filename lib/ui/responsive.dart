import 'package:flutter/material.dart';

import '../core/api.dart';
import 'kit.dart';
import 'modern.dart';

/// Window widths where the member layout changes (web only; the Android/iOS apps keep the phone layout).
/// - below [desktop]: phone, single column, floating bottom navigation
/// - [desktop] and up (tablets included): side navigation instead of the bottom bar, wide content
/// - [wide] and up: cards flow into more columns, hero cards sit side by side
class Breakpoints {
  static const double desktop = 700;
  static const double wide = 1000;
}

bool isDesktopWidth(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.desktop;

/// Maximum width of the page content. Only the member app is responsive for now; every other
/// shell (trainer) keeps the phone-width column.
double contentMaxWidth(BuildContext context) {
  if (!AppNav.responsive) return 640;
  return MediaQuery.sizeOf(context).width >= Breakpoints.desktop ? 1120 : 640;
}

/// Flows [children] into as many equal columns as fit ([minTileWidth] each), keeping their order
/// left-to-right, top-to-bottom. With a single column it is a plain vertical list.
/// Children should not add their own bottom margin: [gap] is used between rows and columns.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minTileWidth = 340, this.gap = 14, this.maxColumns = 3});
  final List<Widget> children;
  final double minTileWidth;
  final double gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final cols = ((c.maxWidth + gap) / (minTileWidth + gap)).floor().clamp(1, maxColumns);
    if (cols == 1 || children.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
      ]);
    }
    final rows = (children.length / cols).ceil();
    return Column(children: [
      for (var r = 0; r < rows; r++) ...[
        if (r > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var k = 0; k < cols; k++) ...[
              if (k > 0) SizedBox(width: gap),
              Expanded(child: r * cols + k < children.length ? children[r * cols + k] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);
  });
}

/// Vertical navigation used instead of the floating bottom bar on desktop-width windows.
class SideNav extends StatelessWidget {
  const SideNav({super.key, required this.index, required this.items, required this.onSelect});
  final int index;
  final List<NavItem> items;
  final ValueChanged<int> onSelect;

  static const width = 248.0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF111A2E) : Colors.white,
        border: Border(right: BorderSide(color: dark ? const Color(0xFF1E2A44) : const Color(0xFFE2E8F0))),
      ),
      child: SafeArea(
        right: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 22),
              child: Row(children: [
                const IconChip(Icons.fitness_center_rounded, color: brand, size: 38, filled: true),
                const SizedBox(width: 10),
                Expanded(child: Text(AppConfig.appName.split(' ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -.3))),
              ]),
            ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: i == index ? brand.withValues(alpha: .12) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      child: Row(children: [
                        Icon(i == index ? items[i].activeIcon : items[i].icon, size: 22, color: i == index ? brand : hint),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(items[i].label, style: TextStyle(fontSize: 14.5, fontWeight: i == index ? FontWeight.w900 : FontWeight.w600, color: i == index ? brand : null)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Keeps single-column pages (QR, profile) at a comfortable reading width inside a wide window.
/// Does nothing outside the responsive member app.
class NarrowPage extends StatelessWidget {
  const NarrowPage({super.key, required this.child, this.maxWidth = 580});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => AppNav.responsive
      ? Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child))
      : child;
}
