import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'assessments_page.dart';
import 'attendance_page.dart';
import 'birthdays_page.dart';
import 'checkin_qr_page.dart';
import 'exercise_library_page.dart';
import 'class_home_page.dart';
import 'classes_page.dart';
import 'commission_page.dart';
import 'documents_page.dart';
import 'progress_page.dart';
import 'activities_page.dart';
import 'sessions_page.dart';
import 'subscriptions_page.dart';
import 'workout_plan_page.dart';
import 'team_page.dart';

class TrainerHomePage extends StatelessWidget {
  const TrainerHomePage({super.key, required this.onNavigate});
  final void Function(int index) onNavigate;

  @override
  Widget build(BuildContext context) {
    return AsyncBody<Map<String, dynamic>>(
      load: () async =>
          asMap((await Session.instance.api.get('/trainer/dashboard'))['data']),
      builder: (context, d, reload) {
        // Class-only trainers get a class-focused home; PT (or PT + class) trainers keep this one unchanged.
        final classOnly = d['isClassOnly'] == true;
        if (Session.instance.user['class_only'] != classOnly) {
          WidgetsBinding.instance.addPostFrameCallback((_) => Session.instance.updateUser({'class_only': classOnly}));
        }
        if (classOnly) return ClassTrainerHome(d: d, onNavigate: onNavigate);
        // cancelled sessions no longer count towards today's workload
        final today = asList(d['today_schedule'])
            .map(asMap)
            .where(
              (e) => !{
                'cancelled',
                'canceled',
              }.contains(str(e['status']).toLowerCase()),
            )
            .toList();
        final activities = asList(d['recent_activities'])
            .map(asMap)
            .take(5)
            .toList();
        final trainer = asMap(d['trainer']);
        final next = today.firstWhere(
          (s) => !{
            'completed',
            'cancelled',
            'canceled',
          }.contains(str(s['status']).toLowerCase()),
          orElse: () => <String, dynamic>{},
        );
        final done = today
            .where((s) => str(s['status']).toLowerCase() == 'completed')
            .length;

        return pageList([
          HeroCard(
            colors: const [
              Color(0xFF111827),
              Color(0xFF4338CA),
              Color(0xFF7C3AED),
            ],
            onTap: () => onNavigate(1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GlassPill(
                      Fmt.date(
                        DateTime.now().toIso8601String(),
                        pattern: 'EEEE, d MMM',
                      ),
                      icon: Icons.today_rounded,
                    ),
                    const Spacer(),
                    if (pick(trainer, ['position']).isNotEmpty)
                      GlassPill(
                        pick(trainer, ['position']),
                        icon: Icons.workspace_premium_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${today.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 56,
                        fontWeight: FontWeight.w900,
                        height: .95,
                        letterSpacing: -2,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        today.length == 1 ? 'sesi\nhari ini' : 'sesi\nhari ini',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (today.isNotEmpty) ...[
                  SoftProgress(done / today.length, height: 7),
                  const SizedBox(height: 6),
                  Text(
                    '$done dari ${today.length} selesai',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: amber,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: next.isEmpty
                            ? const Text(
                                'Tidak ada sesi berikutnya hari ini.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Sesi berikutnya',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Text(
                                        '${Fmt.time(next['start_time'] ?? next['scheduled_at'] ?? next['time'])} •',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Avatar(
                                        name: sessionClientName(next),
                                        photo:
                                            next['client_photo'] ??
                                            next['photo'] ??
                                            asMap(next['member'])['photo'],
                                        size: 26,
                                        onDark: true,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          sessionClientName(next),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Sesi\nbulan ini',
                  value: '${d['monthlySessions'] ?? 0}',
                  icon: Icons.calendar_month_rounded,
                  color: const Color(0xFF7C3AED),
                  current: _trend(d, 'month', 'current'),
                  previous: _trend(d, 'month', 'previous'),
                  trendHint: 'dibanding bulan lalu (periode sama)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Sesi\nminggu ini',
                  value: '${d['weekSessions'] ?? 0}',
                  icon: Icons.event_available_rounded,
                  color: brand,
                  current: _trend(d, 'week', 'current'),
                  previous: _trend(d, 'week', 'previous'),
                  trendHint: 'dibanding minggu lalu (periode sama)',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Klien\naktif',
                  value: '${d['activeClients'] ?? 0}',
                  icon: Icons.groups_rounded,
                  color: emerald,
                  current: _num(asMap(d['clientTrend'])['current']),
                  previous: _num(asMap(d['clientTrend'])['previous']),
                  trendHint: 'dibanding bulan lalu',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MetricTile(
                  label: 'Program\nlatihan',
                  value: '${d['workoutPrograms'] ?? 0}',
                  icon: Icons.assignment_rounded,
                  color: amber,
                  current: _num(asMap(d['programTrend'])['current']),
                  previous: _num(asMap(d['programTrend'])['previous']),
                  trendHint: 'dibanding bulan lalu',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _AvailabilityToggle(),
          const BirthdayBanner(),
          const SectionTitle('Menu trainer'),
          QuickGrid(
            columns: MediaQuery.sizeOf(context).width >= Breakpoints.wide
                ? 5
                : 4,
            items: [
              QuickAction(
                'Sesi',
                Icons.fitness_center,
                brand,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const SubPage(title: 'Sesi', body: SessionsPage()),
                  ),
                ),
              ),
              QuickAction(
                'Komisi',
                Icons.payments_rounded,
                emerald,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerCommissionPage(),
                  ),
                ),
              ),
              QuickAction(
                'Dokumen',
                Icons.folder_copy_rounded,
                const Color(0xFF0D9488),
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerDocumentsPage(),
                  ),
                ),
              ),
              if (d['offersClasses'] == true)
                QuickAction(
                  'Kelas\nsaya',
                  Icons.groups_rounded,
                  const Color(0xFF0891B2),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const SubPage(title: 'Kelas Saya', body: ClassesPage()),
                    ),
                  ),
                ),
              QuickAction(
                'Ulang\ntahun',
                Icons.cake_rounded,
                const Color(0xFFDB2777),
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const BirthdaysPage(),
                  ),
                ),
              ),
              QuickAction(
                'Langganan\nklien',
                Icons.card_membership_rounded,
                brand,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerSubscriptionsPage(),
                  ),
                ),
              ),
              QuickAction(
                'Asesmen\nfitness',
                Icons.monitor_heart_rounded,
                rose,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AssessmentsPage(),
                  ),
                ),
              ),
              QuickAction(
                'Progres\nklien',
                Icons.trending_up_rounded,
                emerald,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerProgressPage(),
                  ),
                ),
              ),
              QuickAction(
                'Pustaka\nlatihan',
                Icons.menu_book_rounded,
                const Color(0xFF4338CA),
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const SubPage(title: 'Pustaka Latihan', body: ExerciseLibraryPage()),
                  ),
                ),
              ),
              QuickAction(
                'Workout\nplan',
                Icons.assignment_rounded,
                amber,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const WorkoutPlanPage(),
                  ),
                ),
              ),
              QuickAction(
                'Kehadiran',
                Icons.history_rounded,
                const Color(0xFF64748B),
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerAttendancePage(),
                  ),
                ),
              ),
              QuickAction(
                'Aktivitas',
                Icons.timeline_rounded,
                const Color(0xFF0EA5E9),
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerActivitiesPage(),
                  ),
                ),
              ),
              if (Session.instance.qrCheckin) QuickAction(
                'QR\ncheck-in',
                Icons.qr_code_2_rounded,
                violet,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerCheckinQrPage(),
                  ),
                ),
              ),
              if (trainer['is_team_leader'] == true)
                QuickAction(
                  'Tim',
                  Icons.group_work_rounded,
                  cyan,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const TrainerTeamPage(),
                    ),
                  ),
                ),
            ],
          ),
          SectionTitle(
            'Jadwal hari ini',
            trailing: PillLink('Semua jadwal', onTap: () => onNavigate(1)),
          ),
          if (today.isEmpty)
            const Panel(
              child: EmptyBox(
                'Tidak ada sesi hari ini.',
                icon: Icons.event_busy_outlined,
              ),
            )
          else
            for (var i = 0; i < today.length; i++)
              _TimelineRow(
                session: today[i],
                first: i == 0,
                last: i == today.length - 1,
              ),
          if (activities.isNotEmpty) ...[
            SectionTitle(
              'Aktivitas terbaru',
              trailing: PillLink(
                'Lihat semua',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TrainerActivitiesPage(),
                  ),
                ),
              ),
            ),
            ResponsiveGrid(
              gap: 10,
              children: [for (final a in activities) ActivityTile(a)],
            ),
          ],
        ]);
      },
    );
  }
}

/// One recent activity (shared with the Aktivitas screen): what happened, to whom, which package, when.
class ActivityTile extends StatelessWidget {
  const ActivityTile(this.a, {super.key});
  final Map<String, dynamic> a;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final isWorkout = str(a['type']) == 'workout';
    final title = pick(a, [
      'title',
    ], isWorkout ? 'Membuat program latihan' : 'Sesi private training');
    final date = str(a['date']).isEmpty
        ? ''
        : Fmt.date(a['date'], pattern: 'd MMM');
    final mode = str(a['training_mode']);
    final dayName = pick(a, ['workout_day']);
    final detail = [
      pick(a, ["package"]),
      [
        date,
        pick(a, ['time_range']),
      ].where((e) => e.isNotEmpty).join(', '),
    ].where((e) => e.isNotEmpty).join(' • ');
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset('assets/timer.webp', width: 42, height: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Avatar(
                      name: pick(a, ['client'], '?'),
                      photo: a['client_photo'],
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pick(a, ['client'], '-'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                if (detail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      detail,
                      style: TextStyle(fontSize: 12, color: hint),
                    ),
                  ),
                if (mode.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _ModeTag(
                          mode == 'workout' ? 'Workout Plan' : 'Berbasis Sesi',
                          mode == 'workout' ? violet : cyan,
                          mode == 'workout'
                              ? Icons.assignment_rounded
                              : Icons.event_available_rounded,
                        ),
                        if (dayName.isNotEmpty)
                          _ModeTag(
                            dayName,
                            amber,
                            Icons.fitness_center_rounded,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            pick(a, ['time']),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11.5,
              color: hint,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small pill telling which kind of PT package an activity belongs to (Berbasis Sesi / Workout Plan).
class _ModeTag extends StatelessWidget {
  const _ModeTag(this.text, this.color, this.icon);
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
      ],
    ),
  );
}

/// One entry of the "today" timeline: time on the left, a dot on a line, then the session card.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.session,
    required this.first,
    required this.last,
  });
  final Map<String, dynamic> session;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final status = str(session['status']).toLowerCase();
    final color = switch (status) {
      'completed' => emerald,
      'in_progress' => amber,
      'cancelled' || 'canceled' => rose,
      _ => brand,
    };
    final line = Theme.of(context).dividerColor;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 44,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                Fmt.time(
                  session['start_time'] ??
                      session['scheduled_at'] ??
                      session['time'],
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Expanded(
                  flex: 0,
                  child: Container(
                    width: 2,
                    height: 16,
                    color: first ? Colors.transparent : line,
                  ),
                ),
                Container(
                  height: 12,
                  width: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: .4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : line,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SessionTile(session, showTime: false),
            ),
          ),
        ],
      ),
    );
  }
}

/// First non-empty text among [keys], skipping values that are objects (a nested `package` or `member`).
String _text(Map m, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = m[k];
    if (v is Map || v is List) continue;
    final t = str(v);
    if (t.isNotEmpty) return t;
  }
  return fallback;
}

/// Client of a session row. The dashboard and schedule send it flat (`client_name`), while the sessions
/// list sends an object: `member: {name, avatar, …}`.
String sessionClientName(Map<String, dynamic> s) {
  final flat = _text(s, ['client_name', 'member_name']);
  if (flat.isNotEmpty) return flat;
  final nested = pick(asMap(s['member']), ['name']);
  if (nested.isNotEmpty) return nested;
  return _text(s, ['client', 'name', 'title'], '-');
}

/// Package / session type of a session row, flat (`package: "PT 12"`) or nested (`package: {name}`).
String sessionPackageName(Map<String, dynamic> s) {
  final pkg = s['package'];
  if (pkg is Map) {
    final n = pick(asMap(pkg), ['name']);
    if (n.isNotEmpty) return n;
  }
  return _text(s, ['package', 'session_type']);
}

/// Session row shared by home, schedule and sessions screens.
class SessionTile extends StatelessWidget {
  const SessionTile(
    this.s, {
    super.key,
    this.trailing,
    this.onTap,
    this.footer,
    this.showTime = true,
    this.showDate = true,
  });
  final Map<String, dynamic> s;
  final Widget? trailing;

  /// Full-width action under the row (e.g. "Mulai latihan").
  final Widget? footer;
  final VoidCallback? onTap;
  final bool showTime;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final start = Fmt.time(s['start_time'] ?? s['scheduled_at'] ?? s['time']);
    final end = Fmt.time(s['end_time']);
    final name = sessionClientName(s);
    final isClass = str(s['type']) == 'class';
    final mode = str(s['training_mode']);
    // workout_day is a name on the dashboard / schedule and an object ({id, name}) on the sessions list.
    final dayName = s['workout_day'] is Map
        ? pick(asMap(s['workout_day']), ['name'])
        : str(s['workout_day']);
    final detail = [
      if (isClass)
        'Kelas${s['participants_count'] != null ? ' • ${toNum(s['participants_count']).toInt()} peserta' : ''}'
      else
        sessionPackageName(s),
      pick(s, ['location']),
    ].where((e) => e.isNotEmpty).join(' • ');
    final date = pick(s, ['date', 'session_date', 'scheduled_date']);
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (showTime) ...[
                Container(
                  width: 56,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: brand.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        start.isEmpty ? '--:--' : start,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: brand,
                        ),
                      ),
                      if (end.isNotEmpty)
                        Text(end, style: TextStyle(fontSize: 11, color: hint)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Avatar(
                name: name,
                photo:
                    s['client_photo'] ??
                    s['photo'] ??
                    asMap(s['member'])['avatar'],
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    if (showDate && date.isNotEmpty)
                      Text(
                        Fmt.date(date, pattern: 'EEE, d MMM yyyy'),
                        style: TextStyle(fontSize: 12, color: hint),
                      ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: hint),
                      ),
                    if (!isClass && mode.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _ModeTag(
                              mode == 'workout'
                                  ? 'Workout Plan'
                                  : 'Berbasis Sesi',
                              mode == 'workout' ? violet : cyan,
                              mode == 'workout'
                                  ? Icons.assignment_rounded
                                  : Icons.event_available_rounded,
                            ),
                            if (dayName.isNotEmpty)
                              _ModeTag(
                                dayName,
                                amber,
                                Icons.fitness_center_rounded,
                              ),
                            if (asMap(s['pending_reschedule']).isNotEmpty)
                              const _ModeTag(
                                'Menunggu jadwal ulang',
                                violet,
                                Icons.event_repeat_rounded,
                              ),
                            if (toNum(s['reschedule_count']) > 0 &&
                                asMap(s['pending_reschedule']).isEmpty)
                              const _ModeTag(
                                'Dijadwal ulang',
                                Color(0xFF64748B),
                                Icons.history_rounded,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (str(s['status']).isNotEmpty) StatusChip(str(s['status'])),
              ?trailing,
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}

class _AvailabilityToggle extends StatefulWidget {
  const _AvailabilityToggle();

  @override
  State<_AvailabilityToggle> createState() => _AvailabilityToggleState();
}

class _AvailabilityToggleState extends State<_AvailabilityToggle> {
  bool? _available;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Session.instance.api
        .get('/trainer/availability')
        .then((res) {
          final d = asMap(res['data']);
          final v =
              d['is_available'] ??
              d['available'] ??
              d['is_available_for_private_training'];
          if (mounted && v != null) {
            setState(() => _available = v == true || v == 1);
          }
        })
        .catchError((_) {});
  }

  Future<void> _toggle(bool v) async {
    setState(() => _busy = true);
    // Send the wanted state explicitly and show what the server saved.
    final res = await runAction(
      context,
      () => Session.instance.api.post(
        '/trainer/availability/toggle',
        body: {'is_available': v},
      ),
      success: v
          ? 'Anda sekarang tersedia untuk private training.'
          : 'Anda sekarang tidak tersedia untuk private training.',
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) _available = asMap(res['data'])['is_available'] == true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final on = _available ?? false;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          IconChip(
            on ? Icons.check_circle_rounded : Icons.do_not_disturb_on_rounded,
            color: on ? emerald : Colors.blueGrey,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tersedia untuk private training',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  'Member bisa memilih Anda saat membeli paket.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).hintColor,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: on,
            onChanged: _busy || _available == null ? null : _toggle,
          ),
        ],
      ),
    );
  }
}

/// Session count for the trend pill; null when the API (older backend) doesn't send it.
num? _trend(Map<String, dynamic> d, String period, String key) {
  return _num(asMap(asMap(d['sessionTrend'])[period])[key]);
}

num? _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');
