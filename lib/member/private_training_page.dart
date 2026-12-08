import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'pt_mode.dart';
import '../ui/reschedule_sheet.dart';
import 'buy_page.dart';

/// Member private training: the active package with progress, upcoming sessions (cancellable),
/// other packages and the session history.
class PrivateTrainingPage extends StatelessWidget {
  const PrivateTrainingPage({super.key});

  static const _violet = [
    Color(0xFF1E1B4B),
    Color(0xFF6D28D9),
    Color(0xFFC026D3),
  ];

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    final since = DateFormat('yyyy-MM-dd')
        .format(DateTime.now().subtract(const Duration(days: 120)));
    Future<Map<String, dynamic>> safe(Future<Map<String, dynamic>> f) =>
        f.catchError((_) => <String, dynamic>{});
    final r = await Future.wait([
      safe(api.get('/member/private-training/dashboard')),
      safe(api.get('/member/private-training/subscriptions')),
      safe(api.get('/member/private-training/sessions?start_date=$since')),
    ]);
    final dash = asMap(r[0]['data']);
    final sessions = asList(r[2]['data']).map(asMap).toList();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final upcoming =
        sessions
            .where(
              (s) =>
                  str(s['status']) == 'scheduled' &&
                  str(s['scheduled_at']).compareTo(today) >= 0,
            )
            .toList()
          ..sort(
            (a, b) => str(a['scheduled_at']).compareTo(str(b['scheduled_at'])),
          );
    final history = sessions.where((s) => !upcoming.contains(s)).toList();
    return {
      'active': dash['has_subscription'] == true
          ? asMap(dash['active_subscription'])
          : <String, dynamic>{},
      'subs': asList(r[1]['data']).map(asMap).toList(),
      'upcoming': upcoming,
      'history': history,
    };
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Private Training',
    body: AsyncBody<Map<String, dynamic>>(
      load: _load,
      builder: (context, d, reload) {
        final active = asMap(d['active']);
        final subs = (d['subs'] as List).cast<Map<String, dynamic>>();
        final upcoming = (d['upcoming'] as List).cast<Map<String, dynamic>>();
        final history = (d['history'] as List).cast<Map<String, dynamic>>();
        final others = subs
            .where(
              (s) =>
                  toNum(s['id']) != toNum(active['id']) &&
                  (str(s['status']).isEmpty ||
                      str(s['status']).toLowerCase() == 'active'),
            )
            .toList();

        return pageList(padding: const EdgeInsets.fromLTRB(16, 8, 16, 110), [
          if (active.isEmpty) _EmptyHero() else _ActiveHero(active),
          if (active.isNotEmpty &&
              ptIsWorkout(asMap(active['package'])) != null) ...[
            const SizedBox(height: 12),
            PtModeCard(subscription: active),
          ],
          const SizedBox(height: 4),
          SectionTitle(
            'Sesi mendatang',
            trailing: PillLink(
              'Beli paket',
              icon: Icons.add_rounded,
              onTap: () => openBuyPage(context, tab: 1),
            ),
          ),
          if (upcoming.isEmpty)
            const Panel(
              child: EmptyBox(
                'Belum ada sesi terjadwal. Hubungi trainer untuk mengatur jadwal.',
                icon: Icons.event_available_rounded,
              ),
            )
          else
            for (final s in upcoming)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _UpcomingCard(s, onChanged: reload),
              ),
          if (others.isNotEmpty) ...[
            const SectionTitle('Paket lainnya'),
            for (final s in others)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _OtherPackage(s),
              ),
          ],
          if (history.isNotEmpty) ...[
            SectionTitle(
              'Riwayat sesi',
              trailing: Text(
                '${history.length} sesi',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final s in history.take(30))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _HistoryRow(s),
              ),
          ],
        ]);
      },
    ),
  );
}

class _EmptyHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) => HeroCard(
    colors: PrivateTrainingPage._violet,
    onTap: () => openBuyPage(context, tab: 1),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const GlassPill(
          'Belum ada paket aktif',
          icon: Icons.info_outline_rounded,
        ),
        const SizedBox(height: 14),
        const Text(
          'Latihan lebih terarah\ndengan trainer pribadi',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
            height: 1.12,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Pilih paket dan trainer favoritmu.',
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 16),
        GlassButton(
          label: 'Lihat paket',
          icon: Icons.arrow_forward_rounded,
          onTap: () => openBuyPage(context, tab: 1),
          solid: true,
        ),
      ],
    ),
  );
}

class _ActiveHero extends StatelessWidget {
  const _ActiveHero(this.a);
  final Map<String, dynamic> a;

  @override
  Widget build(BuildContext context) {
    final trainer = asMap(a['trainer']);
    final total = toNum(a['sessions_total']).toInt();
    final done = toNum(a['sessions_completed']).toInt();
    final left = toNum(a['sessions_remaining']).toInt();
    return HeroCard(
      colors: PrivateTrainingPage._violet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              const GlassPill('Paket aktif', icon: Icons.verified_rounded),
              if (ptModeLabel(asMap(a['package'])) != null)
                GlassPill(
                  ptModeLabel(asMap(a['package']))!,
                  icon: ptModeIcon(ptIsWorkout(asMap(a['package'])) == true),
                ),
              GlassPill(
                's.d. ${Fmt.date(a['end_date'])}',
                icon: Icons.event_rounded,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pick(asMap(a['package']), ['name'], 'Private Training'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        letterSpacing: -.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Avatar(
                          name: pick(trainer, ['name'], '?'),
                          photo: trainer['photo'],
                          size: 34,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pick(trainer, ['name'], 'Belum ada trainer'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Ring(
                value: total > 0 ? left / total : 0,
                size: 92,
                stroke: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$left',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const Text(
                      'sesi sisa',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box('Total', '$total')),
              const SizedBox(width: 10),
              Expanded(child: _box('Selesai', '$done')),
              const SizedBox(width: 10),
              Expanded(child: _box('Sisa', '$left')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _box(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

Widget _dateBadge(BuildContext context, DateTime? d, Color color) => Container(
  width: 54,
  padding: const EdgeInsets.symmetric(vertical: 8),
  decoration: BoxDecoration(
    color: color.withValues(alpha: .12),
    borderRadius: BorderRadius.circular(16),
  ),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        d == null ? '-' : DateFormat('MMM', 'id_ID').format(d).toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          color: color,
          letterSpacing: .6,
        ),
      ),
      Text(
        d == null ? '-' : '${d.day}',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          height: 1.1,
          color: color,
        ),
      ),
      Text(
        d == null ? '' : DateFormat('EEE', 'id_ID').format(d),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    ],
  ),
);

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard(this.s, {required this.onChanged});
  final Map<String, dynamic> s;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final at = str(s['scheduled_at']);
    final d = DateTime.tryParse(at.split(' ').first);
    final time = at.contains(' ') ? at.split(' ').last : '';
    final trainer = asMap(s['trainer']);
    final type = pick(asMap(s['session_type']), ['name'], 'Sesi latihan');
    final mins = toNum(s['duration_minutes']).toInt();
    final hint = Theme.of(context).hintColor;
    final isToday = d != null && DateUtils.isSameDay(d, DateTime.now());
    final req = asMap(s['reschedule_request']);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _dateBadge(context, d, isToday ? emerald : violet),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            type,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        if (isToday) const StatusChip('active'),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${time.isEmpty ? '' : '$time WIB'}${mins > 0 ? ' • $mins menit' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Avatar(
                          name: pick(trainer, ['name'], '?'),
                          photo: trainer['avatar'],
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            pick(trainer, ['name'], '-'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: hint),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (s['can_reschedule'] == true)
                IconButton(
                  tooltip: 'Ajukan jadwal ulang',
                  icon: const Icon(Icons.event_repeat_rounded, color: brand),
                  onPressed: () async {
                    final base = d ?? DateTime.now();
                    final parts = time.split(':');
                    final t = parts.length >= 2
                        ? TimeOfDay(
                            hour: int.tryParse(parts[0]) ?? 9,
                            minute: int.tryParse(parts[1]) ?? 0,
                          )
                        : const TimeOfDay(hour: 9, minute: 0);
                    final done = await showRescheduleSheet(
                      context,
                      title: 'Ajukan jadwal ulang',
                      subject: '$type • ${pick(trainer, ['name'], 'Trainer')}',
                      currentDate: base,
                      currentTime: t,
                      earliest: DateTime.now().add(const Duration(days: 1)),
                      submitLabel: 'Kirim permintaan',
                      successMessage:
                          'Permintaan dikirim. Menunggu persetujuan trainer.',
                      notice: 'Permintaan harus diajukan minimal 24 jam sebelum sesi dan baru berlaku setelah disetujui trainer.',
                      submit: (date, tm, reason) => Session.instance.api.post(
                        '/member/private-training/sessions/${s['id']}/reschedule-request',
                        body: {
                          'scheduled_date': date,
                          'scheduled_start_time': tm,
                          if (reason.isNotEmpty) 'reason': reason,
                        },
                      ),
                    );
                    if (done) await onChanged();
                  },
                ),
              if (s['can_cancel'] == true)
                IconButton(
                  tooltip: 'Batalkan sesi',
                  icon: const Icon(Icons.event_busy_rounded, color: rose),
                  onPressed: () async {
                    if (!await confirm(
                      context,
                      'Batalkan sesi',
                      'Batalkan sesi pada ${Fmt.date(d)} $time?',
                      action: 'Batalkan',
                    )) {
                      return;
                    }
                    if (!context.mounted) return;
                    final ok = await runAction(
                      context,
                      () => Session.instance.api.delete(
                        '/member/private-training/sessions/${s['id']}/cancel',
                      ),
                      success: 'Sesi dibatalkan.',
                    );
                    if (ok != null) await onChanged();
                  },
                ),
            ],
          ),
          if (req.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              decoration: BoxDecoration(
                color: violet.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 18,
                    color: violet,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Menunggu persetujuan trainer: ${Fmt.date(req['date'])} ${req['start_time']}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: violet,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await runAction(
                        context,
                        () => Session.instance.api.delete(
                          '/member/private-training/sessions/${s['id']}/reschedule-request',
                        ),
                        success: 'Permintaan dibatalkan.',
                      );
                      if (ok != null) await onChanged();
                    },
                    child: const Text('Tarik'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OtherPackage extends StatelessWidget {
  const _OtherPackage(this.s);
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final total = toNum(s['sessions_total']).toInt();
    final trainer = asMap(s['trainer']);
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Row(
        children: [
          Avatar(
            name: pick(trainer, ['name'], '?'),
            photo: trainer['avatar'],
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pick(asMap(s['package']), ['name'], 'Private Training'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                Text(
                  '${pick(trainer, ['name'], '-')} • s.d. ${Fmt.date(s['end_date'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: hint),
                ),
                if (ptIsWorkout(asMap(s['package'])) != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PtModeChip(asMap(s['package'])),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${toNum(s['sessions_remaining']).toInt()}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: violet,
                  height: 1,
                ),
              ),
              Text(
                'sisa dari $total',
                style: TextStyle(
                  fontSize: 11,
                  color: hint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.s);
  final Map<String, dynamic> s;

  @override
  Widget build(BuildContext context) {
    final at = str(s['scheduled_at']);
    final d = DateTime.tryParse(at.split(' ').first);
    final time = at.contains(' ') ? at.split(' ').last : '';
    final status = str(s['status']).toLowerCase();
    final color = switch (status) {
      'completed' => emerald,
      'cancelled' || 'canceled' || 'no_show' => rose,
      _ => Colors.blueGrey,
    };
    final hint = Theme.of(context).hintColor;
    final rating = toNum(s['rating']).toInt();
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Fmt.date(d, pattern: 'EEE, d MMM yyyy')}${time.isEmpty ? '' : ' • $time'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  [
                    pick(asMap(s['session_type']), ['name'], 'Sesi latihan'),
                    if (pick(asMap(s['trainer']), ['name']).isNotEmpty)
                      pick(asMap(s['trainer']), ['name']),
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: hint),
                ),
              ],
            ),
          ),
          if (rating > 0) ...[
            const Icon(Icons.star_rounded, size: 16, color: amber),
            Text(
              '$rating',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(width: 8),
          ],
          StatusChip(str(s['status'])),
        ],
      ),
    );
  }
}
