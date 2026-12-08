import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

/// "Kelas Saya": class schedules the trainer teaches, with the participants of each.
/// Segment label that stays on one line and shrinks to fit instead of wrapping.
Widget _segLabel(String text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false));

class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key});

  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  String _range = 'upcoming';

  Future<({Map<String, dynamic> stats, List<Map<String, dynamic>> classes})> _load() async {
    final res = await Session.instance.api.get('/trainer/schedule/classes', query: {'range': _range});
    final data = asMap(res['data']);
    return (stats: asMap(data['stats']), classes: asList(data['classes']).map(asMap).toList());
  }

  @override
  Widget build(BuildContext context) => AsyncBody<({Map<String, dynamic> stats, List<Map<String, dynamic>> classes})>(
    key: ValueKey(_range),
    load: _load,
    builder: (context, data, reload) {
      final classes = data.classes;
      const pad = EdgeInsets.fromLTRB(16, 16, 16, 110);
      final hero = _ClassesHero(data.stats);
      final tabs = Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'upcoming', label: _segLabel('Mendatang')),
            ButtonSegment(value: 'today', label: _segLabel('Hari ini')),
            ButtonSegment(value: 'past', label: _segLabel('Selesai')),
          ],
          selected: {_range},
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
          ),
          onSelectionChanged: (v) => setState(() => _range = v.first),
        ),
      );
      if (classes.isEmpty) {
        return pageList(padding: pad, [hero, tabs, const EmptyBox('Belum ada kelas pada rentang ini.', icon: Icons.event_busy_outlined)]);
      }
      // group by date, keeping the API order (ascending for upcoming/today, descending for past)
      final groups = <String, List<Map<String, dynamic>>>{};
      for (final c in classes) {
        groups.putIfAbsent(pick(c, ['date']), () => []).add(c);
      }
      return pageList(padding: pad, [
        hero,
        tabs,
        for (final g in groups.entries) ...[
          SectionTitle(RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(g.key) ? Fmt.weekday(DateTime.parse(g.key.substring(0, 10))) : g.key),
          ResponsiveGrid(gap: 8, children: [for (final c in g.value) ClassTile(c)]),
        ],
      ]);
    },
  );
}

/// Overview card, same layout as the Sesi page: headline number, attendance ring and three mini stats.
class _ClassesHero extends StatelessWidget {
  const _ClassesHero(this.s);
  final Map<String, dynamic> s;

  int _n(String k) => toNum(s[k]).toInt();

  @override
  Widget build(BuildContext context) {
    final held = _n('held_participants_week');
    final rate = held == 0 ? 0.0 : (_n('attended_week') / held).clamp(0.0, 1.0);
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const GlassPill('Ringkasan kelas', icon: Icons.groups_rounded),
              const SizedBox(height: 12),
              Text('${_n('classes_week')}', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
              const SizedBox(height: 4),
              const Text('Kelas minggu ini', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
          Ring(
            value: rate,
            size: 92,
            stroke: 9,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(held == 0 ? '-' : '${(rate * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1)),
              const Text('hadir', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _HeroStat(Icons.today_rounded, 'Hari ini', _n('today'))),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.event_note_rounded, 'Mendatang', _n('upcoming'))),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.groups_rounded, 'Peserta/mgg', _n('participants_week'))),
        ]),
      ]),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Colors.white, size: 18),
      const SizedBox(height: 8),
      Text('$value', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
    ]),
  );
}

/// One class row: a square photo on the left whose side equals the height of the text block on the right.
/// Tap to show the participants.
class ClassTile extends StatefulWidget {
  const ClassTile(this.c, {super.key});
  final Map<String, dynamic> c;

  @override
  State<ClassTile> createState() => _ClassTileState();
}

class _ClassTileState extends State<ClassTile> {
  /// Photo side and text-block height are the same value, so the photo is always a perfect square
  /// that is exactly as tall as the text next to it.
  static const double _box = 88;
  bool _open = false;

  Map<String, dynamic> get c => widget.c;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final cancelled = str(c['status']) == 'cancelled';
    final count = toNum(c['participants_count']).toInt();
    final capacity = c['capacity'] == null ? null : toNum(c['capacity']).toInt();
    final attended = toNum(c['attended_count']).toInt();
    final full = !cancelled && capacity != null && capacity > 0 && count >= capacity;
    final people = asList(c['participants']).map(asMap).toList();
    final name = pick(c, ['name'], 'Kelas');
    final location = pick(c, ['location']);
    final time = '${Fmt.time(c['start_time'])} – ${Fmt.time(c['end_time'])}';
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => setState(() => _open = !_open),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _thumb(cancelled),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: _box,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, decoration: cancelled ? TextDecoration.lineThrough : null),
                      ),
                    ),
                    AnimatedRotation(turns: _open ? .5 : 0, duration: const Duration(milliseconds: 180), child: Icon(Icons.expand_more_rounded, size: 22, color: hint)),
                  ]),
                  // time as a capsule; Align keeps it as wide as its content instead of stretching
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: (cancelled ? hint : brand).withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.schedule_rounded, size: 13, color: cancelled ? hint : brand),
                        const SizedBox(width: 4),
                        Text(time, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cancelled ? hint : brand)),
                      ]),
                    ),
                  ),
                  if (location.isNotEmpty)
                    Row(children: [
                      Icon(Icons.place_outlined, size: 14, color: hint),
                      const SizedBox(width: 4),
                      Expanded(child: Text(location, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint))),
                    ]),
                  Row(children: [
                    Flexible(
                      child: Text(
                        '$count${capacity != null ? '/$capacity' : ''} peserta${attended > 0 ? ' • $attended hadir' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: hint),
                      ),
                    ),
                    if (cancelled) ...[const SizedBox(width: 6), _tag('Dibatalkan', const Color(0xFFDC2626))],
                    if (full) ...[const SizedBox(width: 6), _tag('Penuh', const Color(0xFFD97706))],
                  ]),
                ]),
              ),
            ),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    if (people.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: brand.withValues(alpha: .10), shape: BoxShape.circle),
                            child: const Icon(Icons.person_add_alt_1_rounded, size: 22, color: brand),
                          ),
                          const SizedBox(height: 8),
                          const Text('Belum ada peserta', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('Member yang mendaftar akan muncul di sini.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: hint)),
                        ]),
                      )
                    else
                      for (final p in people)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Avatar(name: pick(p, ['name']), photo: p['photo'], size: 30),
                            const SizedBox(width: 10),
                            Expanded(child: Text(pick(p, ['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                            if (p['attended'] == true)
                              const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF059669))
                            else
                              Text('Terdaftar', style: TextStyle(fontSize: 11.5, color: hint)),
                          ]),
                        ),
                  ]),
                ),
        ),
      ]),
    );
  }

  Widget _tag(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
  );

  /// Square class photo; a gradient with a dumbbell when the class has none (or the photo fails to load).
  Widget _thumb(bool cancelled) {
    final url = resolveImage(c['image']);
    Widget fallback() => Container(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)])),
      child: Center(child: Icon(Icons.fitness_center_rounded, size: 30, color: Colors.white.withValues(alpha: .5))),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: _box,
        height: _box,
        child: ColorFiltered(
          colorFilter: cancelled ? const ColorFilter.mode(Colors.grey, BlendMode.saturation) : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
          child: url == null
              ? fallback()
              : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback(), loadingBuilder: (_, child, p) => p == null ? child : fallback()),
        ),
      ),
    );
  }
}
