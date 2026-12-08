import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'progress_page.dart';

const _typeLabels = {'initial': 'Asesmen awal', 'progress': 'Progres', 'final': 'Asesmen akhir', 'quarterly': 'Per kuartal', 'annual': 'Tahunan'};

/// Trainer view of one client: profile, membership, PT packages, body progress and session history.
class ClientDetailPage extends StatefulWidget {
  const ClientDetailPage({super.key, required this.client});
  final Map<String, dynamic> client; // the list row (id, name, avatar...) shown while loading

  @override
  State<ClientDetailPage> createState() => _ClientDetailPageState();
}

class _ClientDetailPageState extends State<ClientDetailPage> {
  int _version = 0;

  int get _id => toNum(widget.client['id']).toInt();

  Future<Map<String, dynamic>> _load() async => asMap((await Session.instance.api.get('/trainer/clients/$_id'))['data']);

  Future<void> _record(String name) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => RecordProgressSheet(memberId: _id, name: name));
    if (saved == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Detail klien',
    body: AsyncBody<Map<String, dynamic>>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, c, reload) {
        final name = pick(c, ['name'], pick(widget.client, ['name'], 'Klien'));
        final membership = asMap(asMap(c['membership'])['active_subscription']);
        final subs = asList(c['subscriptions']).map(asMap).toList()
          ..sort((a, b) => (str(a['status']) == 'active' ? 0 : 1).compareTo(str(b['status']) == 'active' ? 0 : 1));
        final assessments = asList(c['assessments']).map(asMap).toList();
        final sessions = asList(c['sessions_history']).map(asMap).toList();

        return pageList([
          _Hero(c: c, name: name, membership: membership),
          const SectionTitle('Paket private training'),
          if (subs.isEmpty)
            const Panel(child: EmptyBox('Belum ada paket PT.', icon: Icons.card_giftcard_outlined))
          else
            for (final s in subs.take(4)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PtCard(s)),
          const SectionTitle('Membership gym'),
          _MembershipCard(active: membership, history: asList(asMap(c['membership'])['subscription_history']).map(asMap).toList()),
          SectionTitle('Progres tubuh', trailing: PillLink('Catat', icon: Icons.add_rounded, onTap: () => _record(name))),
          _BodyProgress(assessments),
          SectionTitle('Riwayat sesi (${sessions.length})'),
          if (sessions.isEmpty)
            const Panel(child: EmptyBox('Belum ada sesi.', icon: Icons.event_busy_outlined))
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (var i = 0; i < sessions.take(8).length; i++) ...[
                  _SessionRow(sessions[i]),
                  if (i != sessions.take(8).length - 1) const Divider(height: 1),
                ],
              ]),
            ),
          const SectionTitle('Data pribadi'),
          _Personal(c),
        ]);
      },
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.c, required this.name, required this.membership});
  final Map<String, dynamic> c;
  final String name;
  final Map<String, dynamic> membership;

  @override
  Widget build(BuildContext context) {
    final level = asMap(c['member_level']);
    final dob = Fmt.parse(c['date_of_birth']);
    final age = dob == null ? null : (DateTime.now().difference(dob).inDays / 365.25).floor();
    final gender = switch (str(c['gender'])) { 'male' => 'Laki-laki', 'female' => 'Perempuan', 'other' => 'Lainnya', _ => '' };
    final active = membership.isNotEmpty;
    return HeroCard(
      colors: const [Color(0xFF111827), Color(0xFF4338CA), Color(0xFF7C3AED)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Avatar(name: name, photo: c['avatar'], size: 72),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.4)),
              const SizedBox(height: 4),
              Text([pick(c, ['member_code']), if (age != null) '$age th', gender].where((e) => e.isNotEmpty).join(' • '), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (str(level['name']).isNotEmpty) GlassPill(str(level['name']), icon: Icons.workspace_premium_rounded),
          GlassPill(active ? 'Membership aktif' : 'Tanpa membership aktif', icon: active ? Icons.verified_rounded : Icons.info_outline_rounded),
        ]),
        const SizedBox(height: 14),
        if (pick(c, ['phone']).isNotEmpty) _contact(context, Icons.phone_rounded, pick(c, ['phone'])),
        if (pick(c, ['email']).isNotEmpty) _contact(context, Icons.mail_outline_rounded, pick(c, ['email'])),
      ]),
    );
  }

  Widget _contact(BuildContext context, IconData icon, String value) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) toast(context, 'Disalin: $value');
      },
      child: Row(children: [
        Icon(icon, color: Colors.white70, size: 17),
        const SizedBox(width: 10),
        Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5))),
        const Icon(Icons.copy_rounded, color: Colors.white54, size: 15),
      ]),
    ),
  );
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar(this.value, this.color);
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: Stack(children: [
      Container(height: 8, color: color.withValues(alpha: .15)),
      FractionallySizedBox(widthFactor: value.clamp(0.0, 1.0), child: Container(height: 8, color: color)),
    ]),
  );
}

class _PtCard extends StatelessWidget {
  const _PtCard(this.s);
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final total = toNum(s['total_sessions'] ?? asMap(s['package'])['sessions_count']).toInt();
    final done = toNum(s['completed_sessions']).toInt();
    final left = toNum(s['remaining_sessions']).toInt();
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconChip(Icons.fitness_center_rounded, color: violet, filled: true, size: 40),
          const SizedBox(width: 12),
          Expanded(child: Text(pick(asMap(s['package']), ['name'], 'Paket PT'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
          StatusChip(str(s['status'])),
        ]),
        const SizedBox(height: 12),
        _ProgressBar(total > 0 ? done / total : 0, violet),
        const SizedBox(height: 8),
        Row(children: [
          Text('$done dari $total sesi selesai', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('Sisa $left', style: const TextStyle(fontWeight: FontWeight.w900, color: violet)),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('${Fmt.date(s['start_date'])} – ${Fmt.date(s['end_date'])}${s['is_priority'] == true ? ' • Prioritas' : ''}', style: TextStyle(fontSize: 12, color: hint)),
        ),
      ]),
    );
  }
}

class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.active, required this.history});
  final Map<String, dynamic> active;
  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    if (active.isEmpty) {
      final last = history.isEmpty ? <String, dynamic>{} : history.first;
      return Panel(
        child: Row(children: [
          const IconChip(Icons.card_membership_outlined, color: Colors.blueGrey, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Tidak ada membership aktif', style: TextStyle(fontWeight: FontWeight.w800)),
              if (last.isNotEmpty) Text('Terakhir ${pick(asMap(last['membership']), ['name'], '-')} • berakhir ${Fmt.date(last['end_date'])}', style: TextStyle(fontSize: 12.5, color: hint)),
            ]),
          ),
        ]),
      );
    }
    final used = toNum(active['percentage_used']) / 100;
    final days = toNum(active['days_remaining']).toInt();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconChip(Icons.card_membership_rounded, color: brand, filled: true, size: 40),
          const SizedBox(width: 12),
          Expanded(child: Text(pick(asMap(active['membership']), ['name'], 'Membership'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
          StatusChip(str(active['status'])),
        ]),
        const SizedBox(height: 12),
        _ProgressBar(used.toDouble(), days <= 7 ? amber : brand),
        const SizedBox(height: 8),
        Row(children: [
          Text('${Fmt.date(active['start_date'])} – ${Fmt.date(active['end_date'])}', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('$days hari lagi', style: TextStyle(fontWeight: FontWeight.w900, color: days <= 7 ? amber : brand)),
        ]),
      ]),
    );
  }
}

class _BodyProgress extends StatelessWidget {
  const _BodyProgress(this.items);
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Panel(child: EmptyBox('Belum ada catatan progres tubuh.\nTekan "Catat" untuk menambahkan.', icon: Icons.monitor_weight_outlined));
    }
    final sorted = [...items]..sort((a, b) => str(b['assessment_date']).compareTo(str(a['assessment_date'])));
    final latest = sorted.first;
    final prev = sorted.length > 1 ? sorted[1] : null;
    String delta(String key) {
      if (prev == null || latest[key] == null || prev[key] == null) return '';
      final d = toNum(latest[key]) - toNum(prev[key]);
      return d == 0 ? '' : '${d > 0 ? '+' : ''}${d.toStringAsFixed(1)}';
    }

    final photos = [latest['front_photo'], latest['side_photo'], latest['back_photo']].map(resolveImage).whereType<String>().toList();
    final hint = Theme.of(context).hintColor;

    Widget metric(String label, String key, String unit, Color color) {
      final v = latest[key];
      final present = v != null && toNum(v) > 0;
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11.5, color: hint, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(present ? '${toNum(v)}$unit' : '-', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
            if (delta(key).isNotEmpty) Text('${delta(key)}$unit', style: TextStyle(fontSize: 11.5, color: hint, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Terakhir ${Fmt.date(latest['assessment_date'])} • ${_typeLabels[str(latest['assessment_type'])] ?? str(latest['assessment_type'])}', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(children: [
          metric('Berat', 'weight', ' kg', brand),
          const SizedBox(width: 8),
          metric('BMI', 'bmi', '', emerald),
          const SizedBox(width: 8),
          metric('Lemak', 'body_fat_percentage', '%', amber),
        ]),
        if (str(latest['recommendations']).isNotEmpty || str(latest['notes']).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(pick(latest, ['recommendations', 'notes']), style: const TextStyle(fontSize: 13, height: 1.4))),
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              for (final url in photos.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(url, height: 72, width: 72, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 72, width: 72))),
                ),
            ]),
          ),
        if (sorted.length > 1) ...[
          const Divider(height: 24),
          for (final a in sorted.skip(1).take(4))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(Fmt.date(a['assessment_date']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                Text(
                  [if (a['weight'] != null && toNum(a['weight']) > 0) '${toNum(a['weight'])} kg', if (a['body_fat_percentage'] != null && toNum(a['body_fat_percentage']) > 0) 'lemak ${toNum(a['body_fat_percentage'])}%'].join(' • '),
                  style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
        ],
      ]),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(this.s);
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 46,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: brand.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(Fmt.date(s['session_date'], pattern: 'd'), style: const TextStyle(color: brand, fontWeight: FontWeight.w900, fontSize: 16, height: 1)),
            Text(Fmt.date(s['session_date'], pattern: 'MMM').toUpperCase(), style: const TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 9.5)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Fmt.time(s['session_time']).isEmpty ? 'Sesi' : 'Pukul ${Fmt.time(s['session_time'])}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            if (pick(s, ['package_name']).isNotEmpty) Text(pick(s, ['package_name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint)),
          ]),
        ),
        StatusChip(str(s['status'])),
      ]),
    );
  }
}

class _Personal extends StatelessWidget {
  const _Personal(this.c);
  final Map<String, dynamic> c;

  @override
  Widget build(BuildContext context) {
    final rows = <MapEntry<String, String>>[
      MapEntry('Tanggal lahir', str(c['date_of_birth']).isEmpty ? '' : Fmt.date(c['date_of_birth'])),
      MapEntry('Alamat', pick(c, ['address'])),
      MapEntry('Kontak darurat', [pick(c, ['emergency_contact_name']), pick(c, ['emergency_contact_phone'])].where((e) => e.isNotEmpty).join(' • ')),
      MapEntry('Kondisi kesehatan', pick(c, ['health_conditions'])),
    ].where((e) => e.value.isNotEmpty).toList();
    if (rows.isEmpty) return const Panel(child: EmptyBox('Belum ada data pribadi.', icon: Icons.badge_outlined));
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(rows[i].key, style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w600))),
              Expanded(child: Text(rows[i].value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.35))),
            ]),
          ),
          if (i != rows.length - 1) const Divider(height: 1),
        ],
      ]),
    );
  }
}
