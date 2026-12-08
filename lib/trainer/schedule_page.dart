import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/responsive.dart';
import 'home_page.dart';

/// Segment label that stays on one line and shrinks to fit instead of wrapping.
Widget _segLabel(String text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false));

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  String _range = 'today';

  /// Entries of the range grouped by date (the API sends one flat list, each entry with its own date).
  Future<List<MapEntry<String, List<Map<String, dynamic>>>>> _load() async {
    final res = await Session.instance.api.get('/trainer/schedule/$_range');
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final e in asList(asMap(res['data'])['schedule']).map(asMap)) {
      groups.putIfAbsent(pick(e, ['date'], 'Jadwal'), () => []).add(e);
    }
    return groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'today', label: _segLabel('Hari ini')),
          ButtonSegment(value: 'week', label: _segLabel('Minggu ini')),
          ButtonSegment(value: 'month', label: _segLabel('Bulan ini')),
        ],
        selected: {_range},
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
          ),
        onSelectionChanged: (v) => setState(() => _range = v.first),
      ),
    ),
    Expanded(
      child: AsyncBody<List<MapEntry<String, List<Map<String, dynamic>>>>>(
        key: ValueKey(_range),
        load: _load,
        builder: (context, groups, reload) {
          if (groups.isEmpty || groups.every((g) => g.value.isEmpty)) {
            return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), const [EmptyBox('Tidak ada sesi pada rentang ini.', icon: Icons.event_busy_outlined)]);
          }
          return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), [
            for (final g in groups)
              if (g.value.isNotEmpty) ...[
                SectionTitle(RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(g.key) ? Fmt.weekday(DateTime.parse(g.key.substring(0, 10))) : g.key),
                ResponsiveGrid(gap: 8, children: [for (final s in g.value) SessionTile(s, showDate: false)]),
              ],
          ]);
        },
      ),
    ),
  ]);
}
