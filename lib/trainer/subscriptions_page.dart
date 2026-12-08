import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'workout_plan_page.dart';

/// Trainer view of the private-training packages their clients hold: who, which package, how many
/// sessions are left and when it ends. Sessions already include the five most recent per package.
class TrainerSubscriptionsPage extends StatelessWidget {
  const TrainerSubscriptionsPage({super.key});

  static const _indigo = [Color(0xFF111827), Color(0xFF4338CA), Color(0xFF7C3AED)];

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/trainer/subscriptions');
    return asList(res['data']).map(asMap).toList();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Langganan Klien',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: _load,
      builder: (context, items, reload) => _SubscriptionsView(items.map(_Sub.new).toList(), onChanged: reload),
    ),
  );
}

enum _Phase { active, expiring, ended }

/// Soft grey for borders and dividers on this screen (the default outline reads as black).
Color _line(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E2A44) : const Color(0xFFE5E7EB);

/// One subscription with the derived numbers the screen needs.
class _Sub {
  _Sub(this.raw)
      : member = asMap(raw['member']),
        package = asMap(raw['package']) {
    final today = DateTime.now();
    final end = Fmt.parse(raw['end_date']);
    daysLeft = end == null ? null : DateTime(end.year, end.month, end.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    total = toNum(raw['total_sessions']).toInt();
    remaining = toNum(raw['remaining_sessions']).toInt();
    used = toNum(raw['used_sessions']).toInt();
    scheduled = toNum(raw['scheduled_sessions']).toInt();
    final live = str(raw['status']).toLowerCase() == 'active' && (daysLeft == null || daysLeft! >= 0) && remaining > 0;
    phase = !live ? _Phase.ended : (daysLeft != null && daysLeft! <= 14 ? _Phase.expiring : _Phase.active);
  }

  final Map<String, dynamic> raw;
  final Map<String, dynamic> member;
  final Map<String, dynamic> package;
  late final int? daysLeft;
  late final int total, remaining, used, scheduled;
  late final _Phase phase;

  String get name => pick(member, ['name'], 'Member');
  /// The API sends the stored path (`members/x.jpg`); photos are served from /storage.
  String? get photo {
    final p = str(member['photo_url']).isNotEmpty ? str(member['photo_url']) : str(member['photo']);
    if (p.isEmpty) return null;
    if (p.startsWith('http') || p.startsWith('/storage/')) return p;
    return '/storage/${p.startsWith('/') ? p.substring(1) : p}';
  }

  String get packageName => pick(package, ['name'], 'Private Training');
  /// Berbasis Workout packages carry a workout plan; everything else runs as plain sessions.
  bool get isWorkout => (str(raw['training_mode']).isNotEmpty ? str(raw['training_mode']) : str(package['training_mode'])) == 'workout';
  Map<String, dynamic>? get plan => raw['plan'] == null ? null : asMap(raw['plan']);
  int get daysPerWeek => toNum(raw['days_per_week']).toInt();
  List<Map<String, dynamic>> get sessions => asList(raw['sessions']).map(asMap).toList();

  /// Status to show: an "active" row that ran out of time or sessions is really finished.
  String get status {
    final s = str(raw['status']).toLowerCase();
    if (s != 'active') return s;
    if (daysLeft != null && daysLeft! < 0) return 'expired';
    return remaining <= 0 ? 'completed' : 'active';
  }
}

class _SubscriptionsView extends StatefulWidget {
  const _SubscriptionsView(this.subs, {required this.onChanged});
  final List<_Sub> subs;
  final VoidCallback onChanged;

  @override
  State<_SubscriptionsView> createState() => _SubscriptionsViewState();
}

class _SubscriptionsViewState extends State<_SubscriptionsView> {
  int _tab = 0; // 0 aktif, 1 segera berakhir, 2 selesai, 3 semua
  String _type = ''; // '' semua tipe, 'session', 'workout'
  String _q = '';

  bool _inTab(_Sub s) => switch (_tab) {
    0 => s.phase != _Phase.ended,
    1 => s.phase == _Phase.expiring,
    2 => s.phase == _Phase.ended,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final subs = widget.subs;
    final live = subs.where((s) => s.phase != _Phase.ended).toList();
    final expiring = subs.where((s) => s.phase == _Phase.expiring).length;
    final remaining = live.fold<int>(0, (a, s) => a + s.remaining);
    final clients = live.map((s) => toNum(s.member['id'])).toSet().length;
    final q = _q.trim().toLowerCase();
    final shown = subs.where(_inTab).where((s) => _type.isEmpty || (_type == 'workout') == s.isWorkout).where((s) => q.isEmpty || s.name.toLowerCase().contains(q) || s.packageName.toLowerCase().contains(q)).toList();
    final counts = [live.length, expiring, subs.length - live.length, subs.length];
    const labels = ['Aktif', 'Segera berakhir', 'Selesai', 'Semua'];

    return pageList(padding: const EdgeInsets.fromLTRB(16, 8, 16, 110), [
      HeroCard(
        colors: TrainerSubscriptionsPage._indigo,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const GlassPill('Langganan klien', icon: Icons.card_membership_rounded),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${live.length}', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
            const SizedBox(width: 10),
            const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('paket aktif', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _heroStat('$clients', 'Klien')),
            const SizedBox(width: 10),
            Expanded(child: _heroStat('$remaining', 'Sesi tersisa')),
            const SizedBox(width: 10),
            Expanded(child: _heroStat('$expiring', 'Segera berakhir', warn: expiring > 0)),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: MetricTile(label: 'Berbasis\nSesi', value: '${live.where((s) => !s.isWorkout).length}', icon: Icons.event_available_rounded, color: cyan)),
        const SizedBox(width: 10),
        Expanded(child: MetricTile(label: 'Workout\nPlan', value: '${live.where((s) => s.isWorkout).length}', icon: Icons.assignment_rounded, color: violet)),
        const SizedBox(width: 10),
        Expanded(child: MetricTile(label: 'Perlu\nbuat plan', value: '${live.where((s) => s.isWorkout && s.plan == null).length}', icon: Icons.assignment_late_rounded, color: amber)),
      ]),
      const SizedBox(height: 14),
      TextField(
        onChanged: (v) => setState(() => _q = v),
        decoration: InputDecoration(
          hintText: 'Cari klien atau paket',
          prefixIcon: const Icon(Icons.search_rounded),
          isDense: true,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _line(context))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: brand, width: 1.5)),
        ),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(label: Text('${labels[i]} (${counts[i]})'), selected: _tab == i, onSelected: (_) => setState(() => _tab = i)),
          ],
        ]),
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final t in const {'': 'Semua tipe', 'session': 'Berbasis Sesi', 'workout': 'Workout Plan'}.entries) ...[
            ChoiceChip(avatar: t.key.isEmpty ? null : Icon(t.key == 'workout' ? Icons.assignment_rounded : Icons.event_available_rounded, size: 16, color: _type == t.key ? null : (t.key == 'workout' ? violet : cyan)), label: Text(t.value), selected: _type == t.key, onSelected: (_) => setState(() => _type = t.key)),
            const SizedBox(width: 8),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      if (shown.isEmpty)
        Panel(child: EmptyBox(subs.isEmpty ? 'Belum ada langganan klien.' : 'Tidak ada langganan pada filter ini.', icon: Icons.card_membership_outlined))
      else
        for (final s in shown) Padding(padding: const EdgeInsets.only(bottom: 12), child: _SubCard(s, onChanged: widget.onChanged)),
    ]);
  }

  Widget _heroStat(String value, String label, {bool warn = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: TextStyle(color: warn ? const Color(0xFFFCD34D) : Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1.1)),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _SubCard extends StatefulWidget {
  const _SubCard(this.s, {required this.onChanged});
  final _Sub s;
  final VoidCallback onChanged;

  @override
  State<_SubCard> createState() => _SubCardState();
}

class _SubCardState extends State<_SubCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final hint = Theme.of(context).hintColor;
    final ended = s.phase == _Phase.ended;
    final accent = ended ? Colors.blueGrey : (s.phase == _Phase.expiring ? amber : brand);
    final progress = s.total > 0 ? s.used / s.total : 0.0;
    final days = s.daysLeft;
    final unlimited = days != null && days > 3650;
    final recent = s.sessions;

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(name: s.name, photo: s.photo, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(s.packageName, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12.5, height: 1.25)),
                  const SizedBox(height: 6),
                  _typeTag(s),
                ]),
              ),
              const SizedBox(width: 8),
              StatusChip(s.status),
            ]),
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${s.remaining}', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1, color: ended ? hint : accent)),
              const SizedBox(width: 6),
              Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('sesi tersisa', style: TextStyle(color: hint, fontWeight: FontWeight.w700, fontSize: 12.5))),
              const SizedBox(width: 8),
              Expanded(child: Text('${s.used} / ${s.total} terpakai', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 10),
            SoftProgress(progress, color: accent, height: 9),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _mini(context, Icons.check_circle_outline_rounded, '${s.used}', 'Selesai', emerald)),
              const SizedBox(width: 8),
              Expanded(child: _mini(context, Icons.event_available_outlined, '${s.scheduled}', 'Terjadwal', violet)),
              const SizedBox(width: 8),
              Expanded(child: _mini(context, Icons.hourglass_bottom_rounded, '${s.remaining}', 'Sisa', accent)),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Icon(Icons.calendar_month_outlined, size: 16, color: hint),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  unlimited ? 'Mulai ${Fmt.date(s.raw['start_date'])} • tanpa batas waktu' : '${Fmt.date(s.raw['start_date'])} – ${Fmt.date(s.raw['end_date'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (!ended && days != null && !unlimited) _dayTag(days),
            ]),
          ]),
        ),
        if (s.isWorkout) _planStrip(context, s),
        if (recent.isNotEmpty) ...[
          Divider(height: 1, thickness: 1, color: _line(context)),
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Text('Sesi terakhir (${recent.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const Spacer(),
                AnimatedRotation(turns: _open ? .5 : 0, duration: const Duration(milliseconds: 180), child: Icon(Icons.expand_more_rounded, color: hint)),
              ]),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(children: [for (final x in recent) _sessionRow(context, x)]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _typeTag(_Sub s) {
    final color = s.isWorkout ? violet : cyan;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.isWorkout ? Icons.assignment_rounded : Icons.event_available_rounded, size: 13, color: color),
        const SizedBox(width: 4),
        Text(s.isWorkout ? 'Workout Plan' : 'Berbasis Sesi', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
        if (s.daysPerWeek > 0) Text(' • ${s.daysPerWeek}x/minggu', style: TextStyle(color: color.withValues(alpha: .8), fontWeight: FontWeight.w700, fontSize: 11.5)),
      ]),
    );
  }

  /// Workout packages: plan status and a shortcut to build or edit it.
  Widget _planStrip(BuildContext context, _Sub s) {
    final plan = s.plan;
    final ended = s.phase == _Phase.ended;
    final hasPlan = plan != null;
    final color = hasPlan ? emerald : amber;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(hasPlan ? Icons.check_circle_rounded : Icons.assignment_late_rounded, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            hasPlan ? 'Plan: ${toNum(plan['days']).toInt()} hari • ${toNum(plan['exercises']).toInt()} latihan' : 'Belum ada workout plan',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        if (!ended)
          TextButton(
            onPressed: () async {
              final changed = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => WorkoutPlanEditorPage(subscriptionId: toNum(s.raw['id']).toInt(), memberName: s.name)));
              if (changed == true) widget.onChanged();
            },
            child: Text(hasPlan ? 'Kelola' : 'Buat plan'),
          ),
      ]),
    );
  }

  Widget _mini(BuildContext context, IconData icon, String value, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
    decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
    child: Column(children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, height: 1.1)),
      Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600)),
    ]),
  );

  Widget _dayTag(int days) {
    final soon = days <= 14;
    final color = soon ? Colors.orange.shade800 : Colors.green.shade700;
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
      child: Text(days == 0 ? 'Berakhir hari ini' : '$days hari lagi', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
    );
  }

  Widget _sessionRow(BuildContext context, Map<String, dynamic> x) {
    final hint = Theme.of(context).hintColor;
    final start = Fmt.time(x['scheduled_start_time']);
    final end = Fmt.time(x['scheduled_end_time']);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Fmt.date(x['scheduled_date'], pattern: 'EEE, d MMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            if (start.isNotEmpty) Text(end.isEmpty ? start : '$start – $end', style: TextStyle(color: hint, fontSize: 12)),
          ]),
        ),
        StatusChip(str(x['status'])),
      ]),
    );
  }
}
