import 'package:flutter/material.dart';

import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'pay_sheet.dart';

/// Colour theme for a membership tier, guessed from its name.
List<Color> tierColors(String name) {
  final n = name.toLowerCase();
  if (n.contains('gold')) return const [Color(0xFF78350F), Color(0xFFD97706), Color(0xFFFBBF24)];
  if (n.contains('silver')) return const [Color(0xFF1E293B), Color(0xFF475569), Color(0xFF94A3B8)];
  if (n.contains('platinum') || n.contains('vip') || n.contains('premium')) return const [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFC026D3)];
  if (n.contains('free') || n.contains('gratis')) return const [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)];
  return const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)];
}

List<String> _stringList(dynamic v) {
  if (v is List) return v.map((e) => str(e is Map ? (e['name'] ?? e['title'] ?? e['label']) : e)).where((e) => e.isNotEmpty).toList();
  if (v is String && v.trim().startsWith('[')) return RegExp(r'"([^"]+)"').allMatches(v).map((m) => m.group(1)!).toList();
  return const [];
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label, this.color);
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: color),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5))),
    ]),
  );
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.colors, required this.pills, required this.title, required this.big, required this.bigLabel});
  final List<Color> colors;
  final List<GlassPill> pills;
  final String title;
  final String big;
  final String bigLabel;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
    child: Stack(children: [
      Positioned(right: -34, top: -44, child: Container(height: 130, width: 130, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .10)))),
      Positioned(right: 40, bottom: -64, child: Container(height: 100, width: 100, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .07)))),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (pills.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Wrap(spacing: 8, runSpacing: 6, children: pills)),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.3))),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(big, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
            Text(bigLabel, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ]),
    ]),
  );
}

class _Perks extends StatelessWidget {
  const _Perks(this.items, this.color);
  final List<String> items;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(children: [
    for (final f in items)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_circle_rounded, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(f, style: const TextStyle(fontSize: 13, height: 1.3))),
        ]),
      ),
  ]);
}

/// Membership package card with a tier-coloured header.
class MembershipPackageCard extends StatelessWidget {
  const MembershipPackageCard({super.key, required this.product, required this.onBought});
  final Product product;
  final VoidCallback onBought;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final raw = p.raw;
    final colors = tierColors(p.name);
    final accent = colors[1];
    final days = toNum(raw['duration_days']).toInt();
    final durationText = pick(raw, ['duration_text']);
    final perDay = days > 0 ? p.price / days : 0;
    final perks = {..._stringList(raw['features']), ..._stringList(raw['benefits'])}.toList();
    final freeze = toNum(raw['max_freeze_days']).toInt();
    final hint = Theme.of(context).hintColor;

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardHeader(
          colors: colors,
          title: p.name,
          big: days > 0 ? '$days' : '-',
          bigLabel: 'hari',
          pills: [
            if (raw['is_popular'] == true) const GlassPill('Terpopuler', icon: Icons.local_fire_department_rounded),
            if (p.subscribed) const GlassPill('Sedang aktif', icon: Icons.verified_rounded),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
              Text(Fmt.rupiah(p.price), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.6, color: accent)),
              if (perDay > 0)
                Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('≈ ${Fmt.rupiah(perDay.round())} / hari', style: TextStyle(fontSize: 12, color: hint, fontWeight: FontWeight.w600))),
            ]),
            if (durationText.isNotEmpty) Text('Berlaku $durationText', style: TextStyle(fontSize: 12.5, color: hint)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (raw['can_freeze'] == true || freeze > 0) _Fact(Icons.pause_circle_outline_rounded, freeze > 0 ? 'Freeze $freeze hari' : 'Bisa freeze', accent),
              if (raw['can_transfer'] == true) _Fact(Icons.swap_horiz_rounded, 'Bisa dipindahtangankan', accent),
            ]),
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.4)),
            ],
            if (perks.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Perks(perks.take(5).toList(), accent),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                final done = await showPaySheet(context, p);
                if (done == true) onBought();
              },
              style: FilledButton.styleFrom(backgroundColor: accent),
              icon: const Icon(Icons.bolt_rounded),
              label: Text(p.subscribed ? 'Beli lagi • ${Fmt.rupiah(p.price)}' : 'Pilih paket • ${Fmt.rupiah(p.price)}'),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Class-credit package card.
class ClassPackageCard extends StatelessWidget {
  const ClassPackageCard({super.key, required this.product, required this.onBought});
  final Product product;
  final VoidCallback onBought;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final raw = p.raw;
    final credits = toNum(raw['credits_count'] ?? raw['credits']).toInt();
    final validity = toNum(raw['validity_days']).toInt();
    final perCredit = toNum(raw['price_per_credit']);
    final all = raw['all_classes'] != false;
    final names = _stringList(raw['class_names']);
    final held = raw['is_already_held'] == true;
    const colors = [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)];
    const accent = Color(0xFF059669);
    final hint = Theme.of(context).hintColor;

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardHeader(
          colors: colors,
          title: p.name,
          big: credits > 0 ? '$credits' : '-',
          bigLabel: 'kredit',
          pills: [
            if (raw['is_popular'] == true) const GlassPill('Terpopuler', icon: Icons.local_fire_department_rounded),
            if (held) const GlassPill('Kredit masih ada', icon: Icons.verified_rounded),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
              Text(Fmt.rupiah(p.price), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.6, color: accent)),
              if (perCredit > 0)
                Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${Fmt.rupiah(perCredit)} / kelas', style: TextStyle(fontSize: 12, color: hint, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (credits > 0) _Fact(Icons.confirmation_number_rounded, '$credits kelas', accent),
              if (validity > 0) _Fact(Icons.event_available_rounded, 'Berlaku $validity hari', accent),
              _Fact(Icons.class_rounded, all ? 'Semua kelas' : 'Kelas tertentu', accent),
            ]),
            if (!all && names.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final n in names.take(8))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: hint.withValues(alpha: .1), borderRadius: BorderRadius.circular(99)),
                    child: Text(n, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ],
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.4)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                final done = await showPaySheet(context, p);
                if (done == true) onBought();
              },
              style: FilledButton.styleFrom(backgroundColor: accent),
              icon: const Icon(Icons.storefront_rounded),
              label: Text('Pilih paket • ${Fmt.rupiah(p.price)}'),
            ),
            const SizedBox(height: 6),
            Center(child: Text('Dibayar di kasir', style: TextStyle(fontSize: 11.5, color: hint))),
          ]),
        ),
      ]),
    );
  }
}

/// Compact card for the dashboard's "Paket unggulan" strip.
class FeaturedPackageTile extends StatelessWidget {
  const FeaturedPackageTile({super.key, required this.data, required this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = pick(data, ['name'], 'Paket');
    final colors = tierColors(name);
    final days = toNum(data['duration_days']).toInt();
    return SizedBox(
      width: 220,
      child: HeroCard(
        colors: colors,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const GlassPill('Unggulan', iconAsset: 'assets/icons/star.png'),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.3)),
            if (days > 0) Text('$days hari', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
          Row(children: [
            Expanded(child: Text(Fmt.rupiah(data['price']), style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
          ]),
        ]),
      ),
    );
  }
}
