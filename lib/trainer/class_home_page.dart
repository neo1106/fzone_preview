import 'package:flutter/material.dart';

import '../core/util.dart';
import '../core/api.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'activities_page.dart';
import 'attendance_page.dart';
import 'birthdays_page.dart';
import 'checkin_qr_page.dart';
import 'classes_page.dart';
import 'documents_page.dart';
import 'team_page.dart';

/// Home for trainers who only teach classes: today's classes, the next class and class/participant counters.
/// (Trainers with private training keep [TrainerHomePage].)
class ClassTrainerHome extends StatelessWidget {
  const ClassTrainerHome({super.key, required this.d, required this.onNavigate});
  final Map<String, dynamic> d;
  final void Function(int index) onNavigate;

  static const _teal = [Color(0xFF083344), Color(0xFF0E7490), Color(0xFF06B6D4)];

  @override
  Widget build(BuildContext context) {
    final cd = asMap(d['classDashboard']);
    final stats = asMap(cd['stats']);
    final trend = asMap(cd['trend']);
    final trainer = asMap(d['trainer']);
    final today = asList(cd['today']).map(asMap).toList();
    final done = today.where((c) => c['is_done'] == true).length;
    final next = today.firstWhere((c) => c['is_done'] != true, orElse: () => <String, dynamic>{});

    num? t(String k, String f) {
      final v = asMap(trend[k])[f];
      return v is num ? v : num.tryParse('${v ?? ''}');
    }
    int n(String k) => toNum(stats[k]).toInt();

    void open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    return pageList([
      HeroCard(
        colors: _teal,
        onTap: () => open(const SubPage(title: 'Kelas Saya', body: ClassesPage())),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            GlassPill(Fmt.date(DateTime.now().toIso8601String(), pattern: 'EEEE, d MMM'), icon: Icons.today_rounded),
            const Spacer(),
            if (pick(trainer, ['position']).isNotEmpty) GlassPill(pick(trainer, ['position']), icon: Icons.workspace_premium_rounded),
          ]),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${today.length}', style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w900, height: .95, letterSpacing: -2)),
            const SizedBox(width: 10),
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('kelas\nhari ini', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, height: 1.15)),
            ),
          ]),
          const SizedBox(height: 14),
          if (today.isNotEmpty) ...[
            SoftProgress(done / today.length, height: 7),
            const SizedBox(height: 6),
            Text('$done dari ${today.length} selesai', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: amber, shape: BoxShape.circle),
                child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: next.isEmpty
                    ? const Text('Tidak ada kelas berikutnya hari ini.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Kelas berikutnya', style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Row(children: [
                          Text('${Fmt.time(next['start_time'])} •', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(pick(next, ['name'], 'Kelas'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                          ),
                        ]),
                        Text(
                          [
                            '${toNum(next['participants_count']).toInt()}${next['capacity'] == null ? '' : '/${toNum(next['capacity']).toInt()}'} peserta',
                            pick(next, ['location']),
                          ].where((e) => e.isNotEmpty).join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ]),
              ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: MetricTile(
            label: 'Kelas\nbulan ini',
            value: '${n('classes_month')}',
            icon: Icons.calendar_month_rounded,
            color: const Color(0xFF7C3AED),
            current: t('classes_month', 'current'),
            previous: t('classes_month', 'previous'),
            trendHint: 'dibanding bulan lalu (periode sama)',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: MetricTile(
            label: 'Kelas\nminggu ini',
            value: '${n('classes_week')}',
            icon: Icons.event_available_rounded,
            color: brand,
            current: t('classes_week', 'current'),
            previous: t('classes_week', 'previous'),
            trendHint: 'dibanding minggu lalu (periode sama)',
          ),
        ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: MetricTile(
            label: 'Peserta\nbulan ini',
            value: '${n('participants_month')}',
            icon: Icons.groups_rounded,
            color: emerald,
            current: t('participants_month', 'current'),
            previous: t('participants_month', 'previous'),
            trendHint: 'dibanding bulan lalu (periode sama)',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: MetricTile(
            label: 'Peserta\nminggu ini',
            value: '${n('participants_week')}',
            icon: Icons.person_add_alt_1_rounded,
            color: amber,
            current: t('participants_week', 'current'),
            previous: t('participants_week', 'previous'),
            trendHint: 'dibanding minggu lalu (periode sama)',
          ),
        ),
      ]),
      const SizedBox(height: 14),
      const BirthdayBanner(),
      const SectionTitle('Menu trainer'),
      QuickGrid(
        columns: MediaQuery.sizeOf(context).width >= Breakpoints.wide ? 5 : 4,
        items: [
          QuickAction('Kelas\nsaya', Icons.groups_rounded, const Color(0xFF0891B2), () => open(const SubPage(title: 'Kelas Saya', body: ClassesPage()))),
          QuickAction('Dokumen', Icons.folder_copy_rounded, const Color(0xFF0D9488), () => open(const TrainerDocumentsPage())),
          QuickAction('Jadwal', Icons.calendar_month_rounded, brand, () => onNavigate(1)),
          QuickAction('Kehadiran', Icons.history_rounded, const Color(0xFF64748B), () => open(const TrainerAttendancePage())),
          if (Session.instance.qrCheckin) QuickAction('QR\ncheck-in', Icons.qr_code_2_rounded, violet, () => open(const TrainerCheckinQrPage())),
          QuickAction('Ulang\ntahun', Icons.cake_rounded, const Color(0xFFDB2777), () => open(const BirthdaysPage())),
          QuickAction('Aktivitas', Icons.timeline_rounded, const Color(0xFF0EA5E9), () => open(const TrainerActivitiesPage())),
          if (trainer['is_team_leader'] == true) QuickAction('Tim', Icons.group_work_rounded, cyan, () => open(const TrainerTeamPage())),
        ],
      ),
      SectionTitle('Kelas hari ini', trailing: PillLink('Semua kelas', onTap: () => open(const SubPage(title: 'Kelas Saya', body: ClassesPage())))),
      if (today.isEmpty)
        const Panel(child: EmptyBox('Tidak ada kelas hari ini.', icon: Icons.event_busy_outlined))
      else
        ResponsiveGrid(gap: 8, children: [for (final c in today) ClassTile(c)]),
    ]);
  }
}
