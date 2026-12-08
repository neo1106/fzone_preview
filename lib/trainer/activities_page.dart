import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'home_page.dart';

/// Trainer: every activity (PT sessions and workout plans created), newest first, filterable and paginated.
class TrainerActivitiesPage extends StatefulWidget {
  const TrainerActivitiesPage({super.key});

  @override
  State<TrainerActivitiesPage> createState() => _TrainerActivitiesPageState();
}

class _TrainerActivitiesPageState extends State<TrainerActivitiesPage> {
  static const _perPage = 20;

  final List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _summary = {};
  String _type = ''; // '', 'session', 'workout'
  String _mode = ''; // '', 'session', 'workout' (package type)
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
  }

  Future<void> _fetch({bool reset = false}) async {
    if (_loading) return;
    if (reset) {
      _page = 0;
      _hasMore = true;
    }
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _items.clear();
    });
    final type = _type, mode = _mode;
    try {
      final res = await Session.instance.api.get('/trainer/activities', query: {
        'page': _page + 1,
        'per_page': _perPage,
        if (type.isNotEmpty) 'type': type,
        if (mode.isNotEmpty) 'mode': mode,
      });
      if (!mounted || type != _type || mode != _mode) return; // filter changed while loading
      setState(() {
        _page++;
        _items.addAll(asList(res['data']).map(asMap));
        _hasMore = asMap(res['meta'])['has_more'] == true;
        if (res['summary'] != null) _summary = asMap(res['summary']);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  void _filter({String? type, String? mode}) {
    setState(() {
      _type = type ?? _type;
      _mode = mode ?? _mode;
    });
    _loading = false;
    _fetch(reset: true);
  }

  String _dayLabel(String date) {
    if (date.isEmpty) return 'Tanpa tanggal';
    final d = Fmt.parse(date);
    if (d == null) return date;
    final today = DateTime.now();
    final diff = DateTime(today.year, today.month, today.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return Fmt.date(date, pattern: 'EEEE, d MMM yyyy');
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Aktivitas',
    body: RefreshIndicator(
      onRefresh: () async {
        _loading = false;
        await _fetch(reset: true);
      },
      child: pageList(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), _children()),
    ),
  );

  List<Widget> _children() {
    final hint = Theme.of(context).hintColor;
    final out = <Widget>[
      _Hero(_summary),
      const SizedBox(height: 14),
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final f in const {'': 'Semua', 'session': 'Sesi', 'workout': 'Pembuatan plan'}.entries)
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(f.value), selected: _type == f.key, onSelected: (_) => _filter(type: f.key))),
        ]),
      ),
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final f in const {'': 'Semua tipe', 'session': 'Berbasis Sesi', 'workout': 'Workout Plan'}.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: f.key.isEmpty ? null : Icon(f.key == 'workout' ? Icons.assignment_rounded : Icons.event_available_rounded, size: 16, color: _mode == f.key ? null : (f.key == 'workout' ? violet : cyan)),
                label: Text(f.value),
                selected: _mode == f.key,
                onSelected: (_) => _filter(mode: f.key),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 6),
    ];

    String? lastDay;
    for (final a in _items) {
      final day = str(a['date']);
      if (day != lastDay) {
        lastDay = day;
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(2, 12, 0, 8),
          child: Text(_dayLabel(day).toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: .8, color: hint)),
        ));
      }
      out.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: ActivityTile(a)));
    }

    if (_error != null) {
      out.add(ErrorBox('$_error'));
      out.add(Center(child: TextButton.icon(onPressed: () => _fetch(reset: _items.isEmpty), icon: const Icon(Icons.refresh_rounded), label: const Text('Coba lagi'))));
    } else if (_loading) {
      out.add(const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())));
    } else if (_items.isEmpty) {
      out.add(const EmptyBox('Belum ada aktivitas.', icon: Icons.history_rounded));
    } else if (_hasMore) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 4),
        child: OutlinedButton.icon(onPressed: _fetch, icon: const Icon(Icons.expand_more_rounded), label: const Text('Muat lebih banyak')),
      ));
    } else {
      out.add(Padding(padding: const EdgeInsets.all(16), child: Center(child: Text('Semua aktivitas sudah ditampilkan.', style: TextStyle(color: hint, fontSize: 12.5)))));
    }
    return out;
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.s);
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final total = toNum(s['sessions']).toInt();
    final done = toNum(s['completed']).toInt();
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const GlassPill('Riwayat aktivitas', icon: Icons.history_rounded),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$total', style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
          const SizedBox(width: 10),
          const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('total sesi', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _stat(Icons.check_circle_rounded, '$done', 'Selesai')),
          const SizedBox(width: 8),
          Expanded(child: _stat(Icons.event_available_rounded, '${toNum(s['by_session_mode']).toInt()}', 'Berbasis Sesi')),
          const SizedBox(width: 8),
          Expanded(child: _stat(Icons.assignment_rounded, '${toNum(s['by_workout_mode']).toInt()}', 'Workout Plan')),
        ]),
        if (toNum(s['plans']) > 0) ...[
          const SizedBox(height: 10),
          GlassPill('${toNum(s['plans']).toInt()} workout plan dibuat', icon: Icons.assignment_turned_in_rounded),
        ],
      ]),
    );
  }

  Widget _stat(IconData icon, String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Colors.white, size: 18),
      const SizedBox(height: 8),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 3),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
    ]),
  );
}
