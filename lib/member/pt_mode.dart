import 'package:flutter/material.dart';

import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// A PT package is either session based (a quota of sessions with a trainer) or workout based
/// (the same sessions plus a workout plan from the trainer, one plan day per session).
/// These helpers read `training_mode` from the API; an older server that does not send it yields `null`
/// and the app simply shows nothing about the mode.
bool? ptIsWorkout(Map<String, dynamic> package) => package['training_mode'] == null ? null : str(package['training_mode']) == 'workout';

String? ptModeLabel(Map<String, dynamic> package) {
  final w = ptIsWorkout(package);
  if (w == null) return null;
  final label = str(package['training_mode_label']);
  return label.isNotEmpty ? label : (w ? 'Berbasis Workout' : 'Berbasis Sesi');
}

IconData ptModeIcon(bool workout) => workout ? Icons.assignment_rounded : Icons.event_available_rounded;

/// One-line explanation used on the purchase card.
String ptModeSummary(bool workout) => workout
    ? 'Sesi bersama trainer ditambah program latihan (workout plan) yang disusun khusus untuk Anda.'
    : 'Kuota sesi bersama trainer. Jadwal dan isi latihan tiap sesi diatur bersama trainer.';

/// Small capsule for lists: "Berbasis Sesi" / "Berbasis Workout".
class PtModeChip extends StatelessWidget {
  const PtModeChip(this.package, {super.key});
  final Map<String, dynamic> package;

  @override
  Widget build(BuildContext context) {
    final w = ptIsWorkout(package);
    if (w == null) return const SizedBox.shrink();
    final color = w ? violet : brand;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ptModeIcon(w), size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(ptModeLabel(package)!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5))),
      ]),
    );
  }
}

/// "How does my active package work?": what it is based on, how sessions are counted and, for a
/// workout package, whether the trainer has made the plan yet.
class PtModeCard extends StatelessWidget {
  const PtModeCard({super.key, required this.subscription});
  final Map<String, dynamic> subscription;

  @override
  Widget build(BuildContext context) {
    final package = asMap(subscription['package']);
    final workout = ptIsWorkout(package);
    if (workout == null) return const SizedBox.shrink();

    final hint = Theme.of(context).hintColor;
    final color = workout ? violet : brand;
    final total = toNum(subscription['sessions_total']).toInt();
    final left = toNum(subscription['sessions_remaining']).toInt();
    final perWeek = toNum(package['sessions_per_week']).toInt();
    final plan = asMap(subscription['workout_plan']);
    final hasPlan = plan['has_plan'] == true;

    Widget row(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 30, width: 30, decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 17, color: color)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            const SizedBox(height: 2),
            Text(body, style: TextStyle(color: hint, fontSize: 12.5, height: 1.35)),
          ]),
        ),
      ]),
    );

    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconChip(ptModeIcon(workout), color: color, size: 44, filled: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Paket ${ptModeLabel(package)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, letterSpacing: -.2)),
              Text(workout ? 'Sesi dengan workout plan' : 'Kuota sesi bersama trainer', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (workout) ...[
            const SizedBox(width: 8),
            _Status(hasPlan ? 'Plan siap' : 'Plan belum ada', hasPlan ? emerald : amber),
          ],
        ]),
        if (workout) ...[
          row(
            Icons.assignment_rounded,
            'Workout plan dari trainer',
            hasPlan
                ? '${toNum(plan['days']).toInt()} hari latihan • ${toNum(plan['exercises']).toInt()} latihan sudah disusun trainer.'
                : 'Trainer sedang menyusun workout plan Anda. Sampai plan siap, sesi berjalan seperti paket sesi biasa.',
          ),
          row(
            Icons.event_repeat_rounded,
            '1 pertemuan = 1 sesi = 1 hari latihan',
            perWeek > 0 ? 'Plan berisi $perWeek hari latihan yang diulang tiap minggu. Tiap sesi mengikuti satu hari latihan.' : 'Tiap sesi mengikuti satu hari latihan di plan Anda.',
          ),
          row(Icons.timelapse_rounded, 'Kuota $total sesi', 'Setiap sesi yang berlangsung mengurangi sisa sesi. Sisa saat ini: $left sesi.'),
        ] else ...[
          row(Icons.event_available_rounded, 'Jadwal bersama trainer', 'Sesi dijadwalkan bersama trainer Anda. Hubungi trainer untuk mengatur waktunya.'),
          row(Icons.fitness_center_rounded, 'Isi latihan diatur trainer', 'Trainer menentukan latihan di setiap sesi sesuai kondisi dan target Anda.'),
          row(Icons.timelapse_rounded, 'Kuota $total sesi', 'Setiap sesi yang berlangsung mengurangi sisa sesi. Sisa saat ini: $left sesi.'),
        ],
      ]),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11.5)),
  );
}
