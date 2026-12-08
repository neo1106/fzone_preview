import 'package:flutter/material.dart';

import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

/// Dashboard blocks that follow the account's roles. Content is decided by the server (`panels` in /staff/home).
const _icons = {
  'timer': Icons.timer_rounded,
  'event': Icons.event_rounded,
  'person_off': Icons.person_off_rounded,
  'alarm': Icons.alarm_rounded,
  'person_add': Icons.person_add_rounded,
  'chat': Icons.chat_rounded,
  'payments': Icons.payments_rounded,
  'receipt': Icons.receipt_long_rounded,
  'wallet': Icons.account_balance_wallet_rounded,
  'chart': Icons.bar_chart_rounded,
  'login': Icons.login_rounded,
  'groups': Icons.groups_rounded,
  'badge': Icons.badge_rounded,
};

const _tones = {'rose': rose, 'amber': amber, 'violet': violet, 'emerald': emerald, 'brand': brand};

/// Number tiles of one panel, two per row on phones.
class PanelStats extends StatelessWidget {
  const PanelStats(this.panel, {super.key, this.onOpen});
  final Map<String, dynamic> panel;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final stats = [for (final s in (panel['stats'] as List? ?? const [])) asMap(s)];
    final columns = MediaQuery.sizeOf(context).width >= Breakpoints.wide ? 3 : 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(str(panel['title'])),
      LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - 10 * (columns - 1)) / columns;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final s in stats)
            SizedBox(
              width: width,
              child: InkWell(
                onTap: onOpen,
                child: MetricTile(label: str(s['label']), value: str(s['value']), icon: _icons[s['icon']] ?? Icons.circle_rounded, color: _tones[s['tone']] ?? brand),
              ),
            ),
        ]);
      }),
    ]);
  }
}

/// Short list below the menu: expiring members, latest sales, staff present.
class PanelList extends StatelessWidget {
  const PanelList(this.panel, {super.key, this.onOpen});
  final Map<String, dynamic> panel;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = [for (final r in (panel['rows'] as List? ?? const [])) asMap(r)];
    final hint = TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(str(panel['list_title'])),
      Panel(
        onTap: onOpen,
        child: rows.isEmpty
            ? Text(str(panel['empty']), style: hint)
            : Column(children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Avatar(name: str(r['title'], '?'), photo: r['photo'], size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(str(r['title']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(str(r['subtitle']), maxLines: 1, overflow: TextOverflow.ellipsis, style: hint),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text(str(r['trailing']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}
