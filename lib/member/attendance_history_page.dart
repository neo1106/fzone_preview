import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Member attendance history: a summary card, then visits grouped by month as a timeline.
class AttendanceHistoryPage extends StatefulWidget {
  const AttendanceHistoryPage({super.key});

  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage> {
  final List<Map<String, dynamic>> _items = [];
  int _page = 0;
  int _last = 1;
  int _total = 0;
  bool _loading = true;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch({bool reset = false}) async {
    if (reset) {
      _page = 0;
      _items.clear();
    }
    setState(() {
      _error = null;
      if (_items.isEmpty) {
        _loading = true;
      } else {
        _more = true;
      }
    });
    try {
      final res = await Session.instance.api.get('/member/attendance/history?per_page=30&page=${_page + 1}');
      final data = asMap(res['data']);
      _items.addAll(asList(data['data']).map(asMap));
      _page = toNum(data['current_page']).toInt();
      _last = toNum(data['last_page']).toInt();
      _total = toNum(data['total']).toInt();
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _more = false;
      });
    }
  }

  DateTime? _day(Map<String, dynamic> a) => Fmt.parse(a['date'] ?? a['attendance_date'] ?? a['created_at'])?.toLocal();

  static int? _minutes(Map<String, dynamic> a) {
    DateTime? t(dynamic v) {
      final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(str(v));
      return m == null ? null : DateTime(2000, 1, 1, int.parse(m[1]!), int.parse(m[2]!));
    }
    final i = t(a['check_in_time']), o = t(a['check_out_time']);
    if (i == null || o == null || !o.isAfter(i)) return null;
    return o.difference(i).inMinutes;
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null && _items.isEmpty) {
      body = ErrorBox(_error!, onRetry: () => _fetch(reset: true));
    } else {
      body = RefreshIndicator(onRefresh: () => _fetch(reset: true), child: _content(context));
    }
    return SubPage(title: 'Riwayat Kehadiran', body: body);
  }

  Widget _content(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final now = DateTime.now();
    final thisMonth = _items.where((a) {
      final d = _day(a);
      return d != null && d.year == now.year && d.month == now.month;
    }).length;
    final last = _items.isEmpty ? null : _day(_items.first);
    final mins = _items.map(_minutes).whereType<int>().toList();
    final avg = mins.isEmpty ? 0 : (mins.reduce((a, b) => a + b) / mins.length).round();

    // Group by month, newest first (the API already sorts newest first).
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final a in _items) {
      final d = _day(a);
      groups.putIfAbsent(d == null ? '-' : DateFormat('MMMM yyyy', 'id_ID').format(d), () => []).add(a);
    }

    return pageList(padding: const EdgeInsets.fromLTRB(16, 8, 16, 110), [
      HeroCard(
        colors: const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const GlassPill('Total kunjungan', icon: Icons.directions_run_rounded),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$_total', style: const TextStyle(color: Colors.white, fontSize: 46, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
            const SizedBox(width: 8),
            const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('kali datang', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _stat('Bulan ini', '$thisMonth×')),
            const SizedBox(width: 10),
            Expanded(child: _stat('Terakhir', last == null ? '-' : DateFormat('d MMM', 'id_ID').format(last))),
            const SizedBox(width: 10),
            Expanded(child: _stat('Rata-rata', avg > 0 ? _dur(avg) : '-')),
          ]),
        ]),
      ),
      const SizedBox(height: 8),
      if (_items.isEmpty)
        const Panel(child: EmptyBox('Belum ada riwayat kehadiran.', icon: Icons.history_rounded))
      else
        for (final e in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            child: Row(children: [
              Text(e.key, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: brand.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                child: Text('${e.value.length}×', style: const TextStyle(color: brand, fontSize: 12, fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
          for (var i = 0; i < e.value.length; i++) _visit(context, e.value[i], first: i == 0, last: i == e.value.length - 1, hint: hint),
        ],
      if (_page < _last)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton(
            onPressed: _more ? null : () => _fetch(),
            child: _more ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2)) : const Text('Muat lebih banyak'),
          ),
        ),
    ]);
  }

  static String _dur(int m) => m >= 60 ? '${m ~/ 60}j ${m % 60}m' : '$m mnt';

  Widget _stat(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))),
    ]),
  );

  Widget _visit(BuildContext context, Map<String, dynamic> a, {required bool first, required bool last, required Color hint}) {
    final d = _day(a);
    final inT = Fmt.time(a['check_in_time']);
    final outT = Fmt.time(a['check_out_time']);
    final m = _minutes(a);
    final branch = str(asMap(a['gym_branch'])['name']);
    final note = str(a['notes']);
    final today = d != null && DateUtils.isSameDay(d, DateTime.now());
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Date badge
        SizedBox(
          width: 50,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(d == null ? '-' : '${d.day}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1, color: today ? brand : null)),
            const SizedBox(height: 2),
            Text(d == null ? '' : DateFormat('EEE', 'id_ID').format(d), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hint)),
          ]),
        ),
        // Timeline rail
        SizedBox(
          width: 22,
          child: Column(children: [
            Expanded(child: Container(width: 2, color: first ? Colors.transparent : Theme.of(context).dividerColor)),
            Container(
              height: 12,
              width: 12,
              decoration: BoxDecoration(color: today ? brand : emerald, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2.5)),
            ),
            Expanded(child: Container(width: 2, color: last ? Colors.transparent : Theme.of(context).dividerColor)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 6),
            child: Panel(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.login_rounded, size: 16, color: emerald),
                    const SizedBox(width: 5),
                    Text(inT.isEmpty ? '-' : inT, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    if (outT.isNotEmpty) ...[
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward_rounded, size: 14, color: hint)),
                      const Icon(Icons.logout_rounded, size: 16, color: rose),
                      const SizedBox(width: 5),
                      Text(outT, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    ],
                  ]),
                  if (m != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: emerald.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
                      child: Text(_dur(m), style: const TextStyle(color: emerald, fontSize: 11.5, fontWeight: FontWeight.w900)),
                    ),
                ]),
                if (branch.isNotEmpty || note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text([if (branch.isNotEmpty) branch, if (note.isNotEmpty) note].join(' • '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint)),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
