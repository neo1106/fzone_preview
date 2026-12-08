import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'pay_sheet.dart';
import 'pt_mode.dart';

/// Who may deliver a package: leaders only, team members, or everyone.
enum PtAudience { leader, member, all }

PtAudience audienceOf(Map<String, dynamic> raw) => switch (str(raw['ownership_type'])) {
  'team_leader' => PtAudience.leader,
  'team_member' => PtAudience.member,
  _ => PtAudience.all,
};

const _leaderColors = [Color(0xFF78350F), Color(0xFFD97706), Color(0xFFFBBF24)];
const _teamColors = [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFC026D3)];

/// Overlapping round trainer photos with a "+N" counter. Leaders get a small crown.
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.trainers, this.max = 4, this.size = 38, this.ring = Colors.white});
  final List<Map<String, dynamic>> trainers;
  final int max;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final shown = trainers.take(max).toList();
    final extra = trainers.length - shown.length;
    final step = size * .66;
    final outer = size + 4; // photo + 2px ring on each side
    final count = shown.length + (extra > 0 ? 1 : 0);
    // Right edge of the last circle, plus room for the crown badge that overhangs it.
    final width = step * (count - 1) + outer + 3;
    return SizedBox(
      height: outer + 4,
      width: width,
      child: Stack(clipBehavior: Clip.none, children: [
        for (var i = 0; i < shown.length; i++)
          Positioned(
            left: i * step,
            top: 4,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
                child: Avatar(name: pick(shown[i], ['name'], '?'), photo: shown[i]['photo'] ?? shown[i]['avatar'], size: size),
              ),
              if (shown[i]['is_leader'] == true || shown[i]['is_team_leader'] == true)
                Positioned(
                  right: -1,
                  top: -3,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(color: amber, shape: BoxShape.circle, border: Border.all(color: ring, width: 1.5)),
                    child: const Icon(Icons.workspace_premium_rounded, size: 10, color: Colors.white),
                  ),
                ),
            ]),
          ),
        if (extra > 0)
          Positioned(
            left: shown.length * step,
            top: 4,
            child: Container(
              height: outer,
              width: outer,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: ink, shape: BoxShape.circle, border: Border.all(color: ring, width: 2)),
              child: Text('+$extra', style: TextStyle(color: Colors.white, fontSize: size * .34, fontWeight: FontWeight.w900)),
            ),
          ),
      ]),
    );
  }
}

class PtPackageCard extends StatefulWidget {
  const PtPackageCard({super.key, required this.product, required this.onBought});
  final Product product;
  final VoidCallback onBought;

  @override
  State<PtPackageCard> createState() => _PtPackageCardState();
}

class _PtPackageCardState extends State<PtPackageCard> {
  late final Future<List<Map<String, dynamic>>> _trainers = Session.instance.api
      .get('/member/private-training/packages/${widget.product.id}/trainers')
      .then((r) => asList(r['data']).map(asMap).toList());

  Product get p => widget.product;
  Map<String, dynamic> get raw => p.raw;

  @override
  Widget build(BuildContext context) {
    final audience = audienceOf(raw);
    final leader = audience == PtAudience.leader;
    final colors = leader ? _leaderColors : _teamColors;
    final accent = leader ? const Color(0xFFD97706) : violet;
    final sessions = toNum(raw['sessions_count']).toInt();
    final minutes = toNum(raw['duration_minutes']).toInt();
    final validity = toNum(raw['validity_days']).toInt();
    final perSession = toNum(raw['price_per_session']);
    final features = _features(raw['features']);
    final hint = Theme.of(context).hintColor;

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
          child: Stack(children: [
            Positioned(right: -34, top: -44, child: Container(height: 120, width: 120, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .10)))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 6, children: [
                GlassPill(leader ? 'Khusus Leader' : audience == PtAudience.member ? 'Trainer Tim' : 'Semua Trainer', icon: leader ? Icons.workspace_premium_rounded : Icons.groups_rounded),
                if (raw['is_popular'] == true) const GlassPill('Populer', icon: Icons.local_fire_department_rounded),
                if (ptModeLabel(raw) != null) GlassPill(ptModeLabel(raw)!, icon: ptModeIcon(ptIsWorkout(raw) == true)),
              ]),
              const SizedBox(height: 14),
              Text(p.name, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.3)),
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(Fmt.rupiah(p.price), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                if (perSession > 0) ...[
                  const SizedBox(width: 8),
                  Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('${Fmt.rupiah(perSession)} / sesi', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700))),
                ],
              ]),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Trainers
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _trainers,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return Row(children: [
                    SizedBox(height: 38, width: 38, child: Center(child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent)))),
                    const SizedBox(width: 10),
                    Text('Memuat trainer…', style: TextStyle(color: hint, fontSize: 12.5)),
                  ]);
                }
                final trainers = snap.data ?? const <Map<String, dynamic>>[];
                if (trainers.isEmpty) {
                  return Row(children: [
                    IconChip(Icons.person_off_outlined, color: hint, size: 38),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Belum ada trainer tersedia', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600))),
                  ]);
                }
                return Row(children: [
                  AvatarStack(trainers: trainers, ring: Theme.of(context).cardTheme.color ?? Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${trainers.length} trainer tersedia', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      Text(
                        leader ? 'Hanya dilayani trainer leader' : _names(trainers),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: hint, fontSize: 12),
                      ),
                    ]),
                  ),
                ]);
              },
            ),
            if (ptIsWorkout(raw) != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(color: accent.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(ptModeIcon(ptIsWorkout(raw)!), size: 18, color: accent),
                  const SizedBox(width: 8),
                  Expanded(child: Text(ptModeSummary(ptIsWorkout(raw)!), style: TextStyle(fontSize: 12.5, height: 1.35, color: hint))),
                ]),
              ),
            ],
            const SizedBox(height: 14),
            // Facts
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (sessions > 0) _Fact(Icons.fitness_center_rounded, '$sessions sesi', accent),
              if (minutes > 0) _Fact(Icons.timer_outlined, '$minutes menit', accent),
              if (validity > 0) _Fact(Icons.event_available_rounded, '$validity hari', accent),
            ]),
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.4)),
            ],
            if (features.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final f in features.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.check_circle_rounded, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f, style: const TextStyle(fontSize: 13, height: 1.3))),
                  ]),
                ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                final done = await showPaySheet(context, p);
                if (done == true) widget.onBought();
              },
              style: FilledButton.styleFrom(backgroundColor: accent),
              icon: const Icon(Icons.bolt_rounded),
              label: Text('Pilih paket • ${Fmt.rupiah(p.price)}'),
            ),
          ]),
        ),
      ]),
    );
  }

  static String _names(List<Map<String, dynamic>> t) {
    final names = t.map((e) => pick(e, ['name'])).where((e) => e.isNotEmpty).toList();
    if (names.length <= 2) return names.join(' & ');
    return '${names.take(2).join(', ')} +${names.length - 2} lainnya';
  }

  static List<String> _features(dynamic v) {
    if (v is List) return v.map((e) => str(e is Map ? (e['name'] ?? e['title'] ?? e['label']) : e)).where((e) => e.isNotEmpty).toList();
    if (v is String && v.trim().startsWith('[')) {
      return RegExp(r'"([^"]+)"').allMatches(v).map((m) => m.group(1)!).toList();
    }
    return const [];
  }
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
      Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5)),
    ]),
  );
}
