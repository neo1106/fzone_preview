import 'package:flutter/material.dart';

import 'client_detail_page.dart';
import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

/// Where a client stands with their PT package, for the clients list.
enum PlanState { active, endingSoon, sessionsUsedUp, expired, cancelled, pending, none }

class ClientPlan {
  const ClientPlan(this.state, this.label, this.color, this.detail);
  final PlanState state;
  final String label; // "Aktif", "Kedaluwarsa", …
  final Color color;
  final String detail; // "s/d 12 Des 2026 • 18 hari lagi"

  bool get isActive => state == PlanState.active || state == PlanState.endingSoon || state == PlanState.sessionsUsedUp;
  bool get isExpired => state == PlanState.expired;
}

/// Calendar day of an API date. A UTC timestamp (`2027-05-04T17:00:00Z` is midnight of 5 May in Jakarta)
/// is read in local time, so the day is not off by one.
DateTime? _dateOnly(dynamic v) {
  final t = str(v);
  if (t.length < 10) return null;
  final d = DateTime.tryParse(t);
  if (d == null) return null;
  final local = d.isUtc ? d.toLocal() : d;
  return DateTime(local.year, local.month, local.day);
}

/// Works out the package state of a client from `subscription` (status, end_date, remaining_sessions).
/// A subscription still flagged `active` whose end date has passed counts as expired.
ClientPlan clientPlan(Map<String, dynamic> client, {DateTime? now}) {
  final sub = asMap(client['subscription']);
  if (sub.isEmpty) return const ClientPlan(PlanState.none, 'Belum ada paket', Color(0xFF64748B), '');
  final today = DateTime((now ?? DateTime.now()).year, (now ?? DateTime.now()).month, (now ?? DateTime.now()).day);
  final status = str(sub['status']).toLowerCase();
  final end = _dateOnly(sub['end_date']);
  final endText = end == null ? '' : Fmt.date(end.toIso8601String(), pattern: 'd MMM yyyy');
  const red = Color(0xFFDC2626), green = Color(0xFF16A34A), amber = Color(0xFFD97706), grey = Color(0xFF64748B);

  if (status == 'cancelled' || status == 'canceled') return ClientPlan(PlanState.cancelled, 'Dibatalkan', grey, endText.isEmpty ? '' : 'Sampai $endText');
  if (status == 'expired' || (end != null && end.isBefore(today))) {
    final ago = end == null ? null : today.difference(end).inDays;
    return ClientPlan(PlanState.expired, 'Kedaluwarsa', red, endText.isEmpty ? '' : 'Berakhir $endText${ago == null ? '' : ' • $ago hari lalu'}');
  }
  if (status != 'active') return ClientPlan(PlanState.pending, StatusChip.labelFor(status), amber, endText.isEmpty ? '' : 's/d $endText');

  final remaining = sub['remaining_sessions'] == null ? null : toNum(sub['remaining_sessions']).toInt();
  final left = end?.difference(today).inDays;
  final until = endText.isEmpty ? '' : 's/d $endText';
  if (remaining != null && remaining <= 0) return ClientPlan(PlanState.sessionsUsedUp, 'Sesi habis', amber, until);
  if (left != null && left <= 7) {
    return ClientPlan(PlanState.endingSoon, left == 0 ? 'Berakhir hari ini' : '$left hari lagi', amber, until);
  }
  return ClientPlan(PlanState.active, 'Aktif', green, left == null ? until : '$until • $left hari lagi');
}

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  String _query = '';
  String _filter = ''; // '', 'active', 'expired'

  @override
  Widget build(BuildContext context) => AsyncBody<List<Map<String, dynamic>>>(
    load: () async => asList((await Session.instance.api.get('/trainer/clients'))['data']).map(asMap).toList(),
    builder: (context, all, reload) {
      final plans = {for (final c in all) c: clientPlan(c)};
      final active = all.where((c) => plans[c]!.isActive).length;
      final expired = all.where((c) => plans[c]!.isExpired).length;
      final attention = all.where((c) => plans[c]!.state == PlanState.endingSoon || plans[c]!.state == PlanState.sessionsUsedUp).length;
      final items = all.where((c) {
        final plan = plans[c]!;
        if (_filter == 'active' && !plan.isActive) return false;
        if (_filter == 'expired' && !plan.isExpired) return false;
        return _query.isEmpty || pick(c, ['name', 'client_name', 'member_name']).toLowerCase().contains(_query) || pick(c, ['member_code']).toLowerCase().contains(_query);
      }).toList();
      return pageList(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), [
        _ClientsHero(total: all.length, active: active, attention: attention, expired: expired),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          decoration: const InputDecoration(hintText: 'Cari klien…', prefixIcon: Icon(Icons.search), isDense: true),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final f in {'': 'Semua (${all.length})', 'active': 'Aktif ($active)', 'expired': 'Kedaluwarsa ($expired)'}.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(f.value), selected: _filter == f.key, onSelected: (_) => setState(() => _filter = f.key)),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          Panel(child: EmptyBox(all.isEmpty ? 'Belum ada klien' : 'Tidak ada klien yang cocok', icon: Icons.groups_outlined, hint: all.isEmpty ? 'Klien muncul setelah membeli paket PT bersamamu.' : 'Ubah kata kunci atau filter di atas.'))
        else
          ResponsiveGrid(gap: 8, minTileWidth: 320, children: [
            for (final c in items) _ClientCard(c, plans[c]!, onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ClientDetailPage(client: c)))),
          ]),
      ]);
    },
  );
}

/// Gradient summary card (same look as the Sessions summary): share of clients with a running package,
/// plus active / nearly finished / expired counts.
class _ClientsHero extends StatelessWidget {
  const _ClientsHero({required this.total, required this.active, required this.attention, required this.expired});
  final int total;
  final int active;
  final int attention;
  final int expired;

  @override
  Widget build(BuildContext context) {
    final rate = total == 0 ? 0.0 : active / total;
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const GlassPill('Ringkasan klien', icon: Icons.groups_rounded),
              const SizedBox(height: 12),
              Text('$total', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
              const SizedBox(height: 4),
              const Text('Total klien', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
          Ring(
            value: rate,
            size: 92,
            stroke: 9,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(rate * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1)),
              const Text('aktif', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _HeroStat(Icons.verified_rounded, 'Aktif', active)),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.hourglass_bottom_rounded, 'Hampir habis', attention)),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.event_busy_rounded, 'Kedaluwarsa', expired)),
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
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _ClientCard extends StatelessWidget {
  const _ClientCard(this.c, this.plan, {required this.onTap});
  final Map<String, dynamic> c;
  final ClientPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final name = pick(c, ['name', 'client_name', 'member_name'], '-');
    final sub = asMap(c['subscription']);
    final pkg = pick(asMap(sub['package']), ['name'], pick(c, ['package_name']));
    final remaining = sub['remaining_sessions'] ?? c['sessions_remaining'];
    final total = asMap(sub['package'])['sessions_count'];
    final showSessions = remaining != null && plan.isActive;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: name, photo: c['photo_url'] ?? c['photo'] ?? c['avatar']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (pick(c, ['member_code']).isNotEmpty) Text(pick(c, ['member_code']), style: TextStyle(fontSize: 12, color: hint)),
            ]),
          ),
          _PlanPill(plan),
        ]),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: plan.color.withValues(alpha: .07), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(pkg.isEmpty ? Icons.info_outline_rounded : Icons.card_giftcard_rounded, size: 18, color: plan.color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pkg.isEmpty ? 'Belum ada paket PT' : pkg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                if (plan.detail.isNotEmpty) Text(plan.detail, style: TextStyle(fontSize: 12, color: plan.state == PlanState.expired ? plan.color : hint, fontWeight: plan.state == PlanState.expired ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
            if (showSessions)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${toNum(remaining).toInt()}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: plan.color, height: 1)),
                Text(total == null ? 'sisa sesi' : 'sisa dari ${toNum(total).toInt()}', style: TextStyle(fontSize: 10.5, color: hint)),
              ]),
          ]),
        ),
      ]),
    );
  }
}

class _PlanPill extends StatelessWidget {
  const _PlanPill(this.plan);
  final ClientPlan plan;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: plan.color.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
    child: Text(plan.label, style: TextStyle(color: plan.color, fontWeight: FontWeight.w800, fontSize: 11.5)),
  );
}
