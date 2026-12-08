import 'package:flutter/material.dart';

import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'crm_page.dart';

/// Where the marketing dashboard can navigate to. The page wires these to routes.
class MarketingActions {
  const MarketingActions({required this.clients, required this.leads, required this.commission, required this.attendance, required this.shortcuts, required this.reload});
  final void Function(String filter) clients;
  final VoidCallback leads;
  final VoidCallback commission;
  final VoidCallback attendance;
  final List<QuickAction> shortcuts;
  final VoidCallback reload;
}

/// Marketing dashboard: sales against target first, then the clients to look after, prospects, and attendance last.
List<Widget> marketingHome(BuildContext context, Map<String, dynamic> home, Map<String, dynamic> panel, MarketingActions go) {
  final summary = asMap(panel['summary']);
  final clients = asList(panel['clients']).map(asMap).toList();
  final leads = asList(panel['leads']).map(asMap).toList();
  final attendance = asMap(home['attendance']);
  final checkIn = str(attendance['check_in']);
  final checkOut = str(attendance['check_out']);
  final due = toNum(summary['due']).toInt();
  final leadTotal = leads.fold<int>(0, (s, l) => s + toNum(l['count']).toInt());
  final hint = Theme.of(context).hintColor;

  return [
    _TargetHero(panel, onTap: go.commission),
    SectionTitle('Klien saya', trailing: PillLink('${toNum(summary['total']).toInt()} klien', onTap: () => go.clients('all'))),
    IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _ClientStat('Akan habis', summary['expiring'], '30 hari ke depan', rose, Icons.hourglass_bottom_rounded, () => go.clients('expiring'))),
        const SizedBox(width: 10),
        Expanded(child: _ClientStat('Baru habis', summary['expired'], '30 hari terakhir', amber, Icons.person_off_rounded, () => go.clients('expired'))),
        const SizedBox(width: 10),
        Expanded(child: _ClientStat('Aktif', summary['active'], 'paket berjalan', emerald, Icons.verified_rounded, () => go.clients('active'))),
      ]),
    ),
    if (due > 0) ...[
      const SizedBox(height: 10),
      Panel(
        onTap: () => go.clients('expiring'),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const IconChip(Icons.alarm_rounded, color: rose, size: 38),
          const SizedBox(width: 12),
          Expanded(child: Text('$due follow-up jatuh tempo hari ini', style: const TextStyle(fontWeight: FontWeight.w800))),
          Icon(Icons.chevron_right_rounded, color: hint),
        ]),
      ),
    ],
    if (go.shortcuts.isNotEmpty) ...[
      const SizedBox(height: 18),
      QuickGrid(columns: MediaQuery.sizeOf(context).width >= Breakpoints.wide ? 8 : 4, items: go.shortcuts),
    ],
    SectionTitle('Perlu dihubungi', trailing: PillLink('Lihat semua', onTap: () => go.clients('expiring'))),
    Panel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: clients.isEmpty
          ? Padding(padding: const EdgeInsets.all(16), child: Text('Tidak ada klien yang habis dalam 30 hari.', style: TextStyle(color: hint)))
          : Column(children: [
              for (final (i, c) in clients.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 68),
                _ContactRow(c, results: panel['results'], channels: panel['channels'], reload: go.reload),
              ],
            ]),
    ),
    SectionTitle('Calon member', trailing: PillLink(leadTotal == 0 ? 'Tambah' : 'Kelola', onTap: go.leads)),
    Panel(
      onTap: go.leads,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: leadTotal == 0
          ? Row(children: [
              const SizedBox(width: 6),
              const IconChip(Icons.person_add_alt_1_rounded, color: violet, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text('Belum ada lead. Catat calon member agar bisa ditindaklanjuti.', style: TextStyle(color: hint, fontSize: 12.5))),
            ])
          : Row(children: [
              for (final l in leads)
                Expanded(
                  child: Column(children: [
                    Text('${toNum(l['count']).toInt()}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: l['stage'] == 'won' ? emerald : (l['stage'] == 'lost' ? rose : null))),
                    const SizedBox(height: 2),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(str(l['label']), style: TextStyle(fontSize: 10.5, color: hint))),
                  ]),
                ),
            ]),
    ),
    const SizedBox(height: 14),
    Panel(
      onTap: go.attendance,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        IconChip(Icons.fingerprint_rounded, color: checkIn.isEmpty ? amber : emerald, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Presensi hari ini', style: TextStyle(fontWeight: FontWeight.w800)),
            Text(checkIn.isEmpty ? (home['qr_checkin'] == false ? 'Lewat mesin fingerprint' : 'Belum presensi') : (checkOut.isEmpty ? 'Masuk ${Fmt.time(checkIn)}' : '${Fmt.time(checkIn)} – ${Fmt.time(checkOut)}'), style: TextStyle(color: hint, fontSize: 12.5)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: hint),
      ]),
    ),
  ];
}

class _TargetHero extends StatelessWidget {
  const _TargetHero(this.panel, {required this.onTap});
  final Map<String, dynamic> panel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final targets = asList(panel['targets']).map(asMap).toList();
    final summary = asMap(panel['summary']);
    final now = DateTime.now();
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day;
    const soft = TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600);

    return HeroCard(
      colors: const [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF0EA5E9)],
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Penjualan baru ${Fmt.date(now.toIso8601String(), pattern: 'MMMM')}', style: soft)),
          GlassPill(daysLeft == 0 ? 'Hari terakhir' : '$daysLeft hari lagi', icon: Icons.schedule_rounded),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(Fmt.rupiah(panel['sales_value']), style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: -.8)),
        ),
        Text('${toNum(panel['sales_count']).toInt()} transaksi  •  ${toNum(summary['new']).toInt()} klien baru', style: soft),
        const SizedBox(height: 14),
        if (targets.isEmpty) const Text('Target belum diatur di konfigurasi komisi.', style: soft),
        // Targets sit side by side, two per row.
        for (var i = 0; i < targets.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: HeroTarget(targets[i])),
            if (i + 1 < targets.length) ...[const SizedBox(width: 16), Expanded(child: HeroTarget(targets[i + 1]))],
          ]),
        ],
      ]),
    );
  }
}

/// One slim target: name, percent, bar, and what is still missing.
class HeroTarget extends StatelessWidget {
  const HeroTarget(this.target, {super.key});
  final Map<String, dynamic> target;

  @override
  Widget build(BuildContext context) {
    final done = target['done'] == true;
    const soft = TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(str(target['label']).replaceFirst('Penjualan ', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
        Text('${toNum(target['percent']).toInt()}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
      ]),
      const SizedBox(height: 5),
      SoftProgress(toNum(target['percent']) / 100, color: done ? const Color(0xFF6EE7B7) : Colors.white, height: 5),
      const SizedBox(height: 4),
      // Full amounts on their own lines; a very long one shrinks rather than being cut or abbreviated.
      for (final line in [
        Fmt.rupiah(target['achieved']),
        if (!done) 'dari ${Fmt.rupiah(target['target'])}',
        done ? 'Tier tertinggi tercapai' : 'Kurang ${Fmt.rupiah(target['remaining'])}',
      ])
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(line, style: soft)),
    ]);
  }
}

class _ClientStat extends StatelessWidget {
  const _ClientStat(this.label, this.value, this.caption, this.color, this.icon, this.onTap);
  final String label;
  final dynamic value;
  final String caption;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      IconChip(icon, color: color, size: 32),
      const SizedBox(height: 10),
      Text('${toNum(value).toInt()}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      Text(caption, maxLines: 2, style: TextStyle(fontSize: 10.5, height: 1.25, color: Theme.of(context).hintColor)),
    ]),
  );
}

/// Compact row: tap to log the contact, the green button opens WhatsApp.
class _ContactRow extends StatelessWidget {
  const _ContactRow(this.client, {required this.results, required this.channels, required this.reload});
  final Map<String, dynamic> client;
  final dynamic results;
  final dynamic channels;
  final VoidCallback reload;

  @override
  Widget build(BuildContext context) {
    final days = toNum(client['days_left']).toInt();
    final left = days > 0 ? '$days hari lagi' : (days == 0 ? 'Hari ini' : 'Lewat ${-days} hari');
    final hint = Theme.of(context).hintColor;
    final contacted = str(client['last_contact']);
    return InkWell(
      onTap: () => logClientContact(context, client, results, channels, reload),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(children: [
          Avatar(name: str(client['name'], '?'), photo: client['photo'], size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(client['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(str(client['package']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 11.5)),
              const SizedBox(height: 3),
              Text(
                contacted.isEmpty ? left : '$left  •  dihubungi ${Fmt.date(contacted, pattern: 'd MMM')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: days < 0 ? amber : (days <= 7 ? rose : brand)),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'WhatsApp',
            onPressed: () => openWhatsapp(context, str(client['whatsapp'])),
            icon: const Icon(Icons.chat_rounded, size: 20),
            style: IconButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
          ),
        ]),
      ),
    );
  }
}
