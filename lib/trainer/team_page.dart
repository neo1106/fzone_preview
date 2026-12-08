import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Team leader page: team progress only (members, sessions, classes, last six months). No commission or revenue.
class TrainerTeamPage extends StatefulWidget {
  const TrainerTeamPage({super.key});

  @override
  State<TrainerTeamPage> createState() => _TrainerTeamPageState();
}

const _monthNames = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

class _TrainerTeamPageState extends State<TrainerTeamPage> {
  late final DateTime _thisMonth = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _month = _thisMonth;

  bool get _isCurrent => _month == _thisMonth;
  String get _label => '${_monthNames[_month.month - 1]} ${_month.year}';
  String get _query => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  void _shift(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  Future<void> _pick() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Pilih bulan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          for (var i = 0; i < 12; i++)
            Builder(builder: (context) {
              final m = DateTime(_thisMonth.year, _thisMonth.month - i);
              return ListTile(
                title: Text('${_monthNames[m.month - 1]} ${m.year}', style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: m == _month ? const Icon(Icons.check_rounded, color: brand) : null,
                onTap: () => Navigator.pop(context, m),
              );
            }),
        ]),
      ),
    );
    if (picked != null) setState(() => _month = picked);
  }

  Widget _monthBar(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
    child: Row(children: [
      IconButton(tooltip: 'Bulan sebelumnya', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
        child: TextButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.calendar_month_rounded, size: 18),
          label: Text(_label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        ),
      ),
      IconButton(tooltip: 'Bulan berikutnya', onPressed: _isCurrent ? null : () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
    ]),
  );

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    final q = {'month': _query};
    final r = await Future.wait([
      api.get('/trainer/team/performance', query: q),
      api.get('/trainer/team/members', query: q),
    ]);
    return {'performance': asMap(r[0]['data']), 'members': asMap(r[1]['data'])};
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Tim',
    body: Column(children: [
      _monthBar(context),
      Expanded(child: AsyncBody<Map<String, dynamic>>(
      key: ValueKey(_query),
      load: _load,
      builder: (context, d, reload) {
        final month = asMap(asMap(d['performance'])['current_month']);
        final history = asList(asMap(d['performance'])['monthly_performance']).map(asMap).toList();
        final members = asList(asMap(d['members'])['members']).map(asMap).toList()
          ..sort((a, b) => toNum(asMap(b['stats'])['this_month_sessions']).compareTo(toNum(asMap(a['stats'])['this_month_sessions'])));
        final active = members.where((m) => m['is_active'] == true).length;

        final content = pageList([
          // ---------------------------------------------------------------- overview
          HeroCard(
            colors: const [Color(0xFF064E3B), Color(0xFF0F766E), Color(0xFF2DD4BF)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GlassPill(_isCurrent ? 'Ringkasan bulan ini' : 'Ringkasan $_label', icon: Icons.insights_rounded),
                const Spacer(),
                GlassPill('$active/${members.length} aktif', icon: Icons.group_rounded),
              ]),
              const SizedBox(height: 16),
              const Text('Sesi tim', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text('${toNum(month['total_sessions']).toInt()}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _glassStat('Anggota', '${members.length}')),
                const SizedBox(width: 10),
                Expanded(child: _glassStat('Aktif', '$active')),
                const SizedBox(width: 10),
                Expanded(child: _glassStat('Kelas', '${toNum(month['total_classes']).toInt()}')),
              ]),
            ]),
          ),
          if (history.isNotEmpty) ...[
            const SectionTitle('Sesi 6 bulan terakhir'),
            Panel(child: _SessionBars(history: history)),
          ],

          // ---------------------------------------------------------------- members
          SectionTitle('Anggota tim (${members.length})'),
          if (members.isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('$active dari ${members.length} anggota aktif', style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600))),
          if (members.isEmpty)
            const Panel(child: EmptyBox('Belum ada anggota tim.', icon: Icons.group_outlined))
          else
            for (var i = 0; i < members.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _MemberCard(members[i], rank: i + 1, current: _isCurrent, onRemoved: reload)),
        ]);

        return Stack(children: [
          Positioned.fill(child: content),
          Positioned(
            right: 16,
            bottom: 104,
            child: FloatingActionButton(
              tooltip: 'Tambah anggota',
              shape: const CircleBorder(),
              backgroundColor: brand,
              foregroundColor: Colors.white,
              onPressed: () async {
                final added = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _AddMemberSheet());
                if (added == true) reload();
              },
              child: const Icon(Icons.add_rounded),
            ),
          ),
        ]);
      },
    )),
    ]),
  );

  Widget _glassStat(String label, String value) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
      const SizedBox(height: 3),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))),
    ]),
  );
}

class _SessionBars extends StatelessWidget {
  const _SessionBars({required this.history});
  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    final max = history.map((h) => toNum(h['sessions'])).fold<num>(0, (a, b) => a > b ? a : b);
    final hint = Theme.of(context).hintColor;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Sesi tim per bulan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: hint)),
      const SizedBox(height: 8),
      SizedBox(
        height: 150,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < history.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${toNum(history[i]['sessions']).toInt()}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: i == history.length - 1 ? brand : hint)),
                  const SizedBox(height: 4),
                  Container(
                    height: max <= 0 ? 4 : (96 * (toNum(history[i]['sessions']) / max)).clamp(4, 96).toDouble(),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: i == history.length - 1 ? [brand, cyan] : [brand.withValues(alpha: .35), brand.withValues(alpha: .2)]),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(str(history[i]['month']).split(' ').first, style: TextStyle(fontSize: 11, color: hint, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard(this.m, {required this.rank, required this.current, required this.onRemoved});
  final bool current;
  final Map<String, dynamic> m;
  final int rank;
  final VoidCallback onRemoved;

  Future<void> _remove(BuildContext context) async {
    final name = pick(m, ['name'], 'anggota ini');
    if (!await confirm(context, 'Keluarkan dari tim', '$name akan dikeluarkan dari tim Anda. Akun dan riwayat trainer tetap ada, tetapi pendapatannya tidak lagi dihitung ke komisi tim Anda.', action: 'Keluarkan')) return;
    if (!context.mounted) return;
    final ok = await runAction(context, () => Session.instance.api.delete('/trainer/team/members/${m['id']}'), success: '$name dikeluarkan dari tim.');
    if (ok != null) onRemoved();
  }

  @override
  Widget build(BuildContext context) {
    final stats = asMap(m['stats']);
    final hint = Theme.of(context).hintColor;
    final spec = asList(m['specializations']).map((e) => str(e)).where((e) => e.isNotEmpty).join(', ');
    final active = m['is_active'] == true;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            Avatar(name: pick(m, ['name'], '?'), photo: m['photo'], size: 46),
            if (rank <= 3 && toNum(stats['this_month_sessions']) > 0)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  height: 20,
                  width: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: [amber, const Color(0xFF94A3B8), const Color(0xFFB45309)][rank - 1], shape: BoxShape.circle, border: Border.all(color: Theme.of(context).cardTheme.color ?? Colors.white, width: 2)),
                  child: Text('$rank', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                ),
              ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(m, ['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              if (spec.isNotEmpty) Text(spec, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: hint)),
            ]),
          ),
          StatusChip(active ? 'active' : 'expired'),
          PopupMenuButton<String>(
            tooltip: 'Menu anggota',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (_) => _remove(context),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'remove', child: Row(children: [Icon(Icons.person_remove_alt_1_rounded, color: Colors.red.shade600, size: 20), const SizedBox(width: 10), Text('Keluarkan dari tim', style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.w700))])),
            ],
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _stat(current ? 'Sesi bulan ini' : 'Sesi', '${toNum(stats['this_month_sessions']).toInt()}', brand)),
          Expanded(child: _stat('Selesai', '${toNum(stats['completed_sessions']).toInt()}/${toNum(stats['total_sessions']).toInt()}', violet)),
        ]),
      ]),
    );
  }

  Widget _stat(String label, String value, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
    const SizedBox(height: 2),
    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color))),
  ]);
}

/// Trainers of the same gym who are not in a team yet; picking one adds them to this team.
class _AddMemberSheet extends StatefulWidget {
  const _AddMemberSheet();

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  String _query = '';
  int? _busyId;

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/trainer/team/available-trainers');
    return asList(asMap(res['data'])['trainers']).map(asMap).toList();
  }

  Future<void> _add(Map<String, dynamic> t) async {
    final name = pick(t, ['name'], 'trainer ini');
    if (!await confirm(context, 'Tambah anggota', 'Tambahkan $name ke tim Anda?', action: 'Tambahkan')) return;
    if (!mounted) return;
    setState(() => _busyId = toNum(t['id']).toInt());
    final ok = await runAction(context, () => Session.instance.api.post('/trainer/team/members', body: {'trainer_id': t['id']}), success: '$name ditambahkan ke tim.');
    if (!mounted) return;
    setState(() => _busyId = null);
    if (ok != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Tambah anggota tim', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text('Trainer aktif di gym Anda yang belum punya tim.', style: TextStyle(color: hint, fontSize: 12.5)),
            const SizedBox(height: 12),
            TextField(onChanged: (v) => setState(() => _query = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Cari trainer…', prefixIcon: Icon(Icons.search), isDense: true)),
            const SizedBox(height: 10),
            Flexible(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _load(),
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
                  if (snap.hasError) return ErrorBox('${snap.error}');
                  final all = snap.data ?? const <Map<String, dynamic>>[];
                  final items = _query.isEmpty ? all : all.where((t) => pick(t, ['name']).toLowerCase().contains(_query)).toList();
                  if (items.isEmpty) return EmptyBox(all.isEmpty ? 'Tidak ada trainer yang bisa ditambahkan.' : 'Trainer tidak ditemukan.', icon: Icons.group_off_outlined);
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final t = items[i];
                      final spec = asList(t['specializations']).map((e) => str(e)).where((e) => e.isNotEmpty).join(', ');
                      final stats = asMap(t['stats']);
                      final busy = _busyId == toNum(t['id']).toInt();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Avatar(name: pick(t, ['name'], '?'), photo: t['photo'], size: 44),
                        title: Text(pick(t, ['name'], '-'), style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text([if (spec.isNotEmpty) spec, '${toNum(stats['completed_sessions']).toInt()} sesi selesai'].join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: busy
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : FilledButton(onPressed: _busyId == null ? () => _add(t) : null, style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 16)), child: const Text('Tambah')),
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
