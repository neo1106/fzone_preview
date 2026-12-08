import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'checkin_qr_page.dart';

/// Trainer's own attendance: today's status, this month's totals, and the history grouped by day.
class TrainerAttendancePage extends StatefulWidget {
  const TrainerAttendancePage({super.key});

  @override
  State<TrainerAttendancePage> createState() => _TrainerAttendancePageState();
}

class _TrainerAttendancePageState extends State<TrainerAttendancePage> {
  int _days = 30; // 7, 30 or 0 (all loaded)

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('${Session.instance.prefix}/attendance/recent', query: {'limit': 150});
    return asList(asMap(res['data'])['attendances']).map(asMap).toList();
  }

  static String _hm(num minutes) {
    final m = minutes.toInt();
    if (m <= 0) return '0m';
    final h = m ~/ 60;
    final r = m % 60;
    return h == 0 ? '${r}m' : (r == 0 ? '${h}j' : '${h}j ${r}m');
  }

  /// Minutes of an open (not yet checked out) record, counted up to now.
  static int _openMinutes(Map<String, dynamic> a) {
    final day = Fmt.parse(a['attendance_date']);
    final t = str(a['check_in_time']);
    if (day == null || t.length < 5) return 0;
    final start = DateTime(day.year, day.month, day.day, int.tryParse(t.substring(0, 2)) ?? 0, int.tryParse(t.substring(3, 5)) ?? 0);
    final diff = DateTime.now().difference(start).inMinutes;
    return diff < 0 ? 0 : diff;
  }

  static int _minutes(Map<String, dynamic> a) => str(a['check_out_time']).isEmpty ? _openMinutes(a) : toNum(a['duration_minutes']).toInt();

  String _dayTitle(String ymd) {
    final d = DateTime.tryParse(ymd);
    if (d == null) return ymd;
    final today = DateTime.now();
    final diff = DateTime(today.year, today.month, today.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return Fmt.date(ymd, pattern: 'EEEE, d MMM yyyy');
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Kehadiran',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: _load,
      builder: (context, all, reload) {
        final now = DateTime.now();
        final todayKey = Fmt.ymd(now);
        final monthPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        final todayRows = all.where((a) => str(a['attendance_date']) == todayKey).toList();
        final open = todayRows.where((a) => str(a['check_out_time']).isEmpty).firstOrNull;
        final monthRows = all.where((a) => str(a['attendance_date']).startsWith(monthPrefix)).toList();
        final monthDays = monthRows.map((a) => str(a['attendance_date'])).toSet().length;
        final monthMinutes = monthRows.fold<int>(0, (sum, a) => sum + _minutes(a));

        final cutoff = _days == 0 ? null : Fmt.ymd(now.subtract(Duration(days: _days)));
        final rows = all.where((a) => cutoff == null || str(a['attendance_date']).compareTo(cutoff) >= 0).toList();
        final groups = <String, List<Map<String, dynamic>>>{};
        for (final a in rows) {
          groups.putIfAbsent(str(a['attendance_date']), () => []).add(a);
        }
        final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

        return pageList([
          // ---------------------------------------------------------------- overview
          HeroCard(
            colors: open != null ? const [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)] : const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GlassPill(open != null ? 'Sedang bekerja' : (todayRows.isNotEmpty ? 'Sudah check-out' : (Session.instance.qrCheckin ? 'Belum check-in hari ini' : 'Dari mesin fingerprint')), icon: open != null ? Icons.timelapse_rounded : Icons.event_available_rounded),
                const Spacer(),
                if (Session.instance.qrCheckin) PillLink('QR check-in', onDark: true, icon: Icons.qr_code_2_rounded, onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const TrainerCheckinQrPage()))),
              ]),
              const SizedBox(height: 14),
              Text(
                open != null ? 'Masuk ${Fmt.time(open['check_in_time'])}' : (todayRows.isNotEmpty ? 'Hari ini ${_hm(todayRows.fold<int>(0, (s, a) => s + _minutes(a)))}' : 'Belum ada presensi hari ini'),
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.5),
              ),
              if (open != null) Text('Berjalan ${_hm(_openMinutes(open))}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: _glass('Hari hadir bulan ini', '$monthDays hari')),
                const SizedBox(width: 10),
                Expanded(child: _glass('Total jam kerja', _hm(monthMinutes))),
                const SizedBox(width: 10),
                Expanded(child: _glass('Rata-rata / hari', monthDays == 0 ? '-' : _hm(monthMinutes ~/ monthDays))),
              ]),
            ]),
          ),

          // ---------------------------------------------------------------- history
          const SizedBox(height: 14),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in const [(7, '7 hari'), (30, '30 hari'), (0, 'Semua')])
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(f.$2), selected: _days == f.$1, onSelected: (_) => setState(() => _days = f.$1))),
            ]),
          ),
          if (dates.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 12), child: Panel(child: EmptyBox('Belum ada presensi pada periode ini.', icon: Icons.history_rounded)))
          else
            for (final date in dates) ...[
              SectionTitle(_dayTitle(date), trailing: Text('Total ${_hm(groups[date]!.fold<int>(0, (s, a) => s + _minutes(a)))}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor))),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < groups[date]!.length; i++) ...[
                    _Row(groups[date]![i], minutes: _hm(_minutes(groups[date]![i]))),
                    if (i != groups[date]!.length - 1) const Divider(height: 1),
                  ],
                ]),
              ),
            ],
        ]);
      },
    ),
  );

  Widget _glass(String label, String value) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 2, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, height: 1.15)),
      const SizedBox(height: 4),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
    ]),
  );
}

/// One check-in / check-out pair.
class _Row extends StatelessWidget {
  const _Row(this.a, {required this.minutes});
  final Map<String, dynamic> a;
  final String minutes;

  static const _methods = {'pin': 'PIN', 'qr_code': 'QR', 'qr': 'QR', 'manual': 'Manual', 'manual_staff': 'Manual', 'face': 'Wajah', 'fingerprint': 'Sidik jari'};

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final out = str(a['check_out_time']).isEmpty;
    final inTime = Fmt.time(a['check_in_time']);
    final outTime = Fmt.time(a['check_out_time']);
    final method = _methods[str(a['check_in_method'])] ?? str(a['check_in_method']);
    final color = out ? amber : emerald;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        IconChip(out ? Icons.timelapse_rounded : Icons.check_circle_rounded, color: color, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(inTime.isEmpty ? '--:--' : inTime, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward_rounded, size: 15, color: hint)),
              Text(out ? 'sekarang' : outTime, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: out ? hint : null)),
            ]),
            const SizedBox(height: 2),
            Text([if (method.isNotEmpty) 'Via $method', if (minutes != '0m') minutes].join(' • '), style: TextStyle(fontSize: 12.5, color: hint)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
          child: Text(out ? 'Bekerja' : 'Selesai', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
        ),
      ]),
    );
  }
}
