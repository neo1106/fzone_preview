import 'package:flutter/material.dart';

import '../core/util.dart';
import '../ui/modern.dart';
import 'marketing_home.dart';

/// Manager and owner hero: the club's sales this month against the Club Leader target.
class AchievementHero extends StatelessWidget {
  const AchievementHero(this.achievement, {super.key});
  final Map<String, dynamic> achievement;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final parts = asList(a['parts']).map(asMap).toList();
    final percent = toNum(a['percent']).toInt();
    final now = DateTime.now();
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day;
    const soft = TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600);

    return HeroCard(
      colors: const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Pencapaian klub ${Fmt.date(now.toIso8601String(), pattern: 'MMMM')}', style: soft)),
          GlassPill(daysLeft == 0 ? 'Hari terakhir' : '$daysLeft hari lagi', icon: Icons.schedule_rounded),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(Fmt.rupiah(a['achieved']), style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: -.8)),
        ),
        // Inactive tiers are only a reference, so say so next to the number.
        Text('$percent% dari ${Fmt.rupiah(a['target'])}  •  ${str(a['tier'])}${a['active'] == true ? '' : ' (acuan)'}', style: soft),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, p) in parts.indexed) ...[if (i > 0) const SizedBox(width: 16), Expanded(child: HeroTarget(p))],
        ]),
      ]),
    );
  }
}
