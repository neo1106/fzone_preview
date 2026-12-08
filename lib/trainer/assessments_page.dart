import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'assessment_sheet.dart';
import 'client_detail_page.dart';

const _typeLabels = {'initial': 'Awal', 'progress': 'Progres', 'final': 'Akhir', 'quarterly': 'Kuartal', 'annual': 'Tahunan'};
const _typeColors = {'initial': brand, 'progress': emerald, 'final': violet, 'quarterly': amber, 'annual': cyan};

Color _typeColor(String t) => _typeColors[t] ?? Colors.blueGrey;
String _typeLabel(String t) => _typeLabels[t] ?? t;

/// Trainer: fitness assessments of all clients with coverage, filters, and a way to start a new one.
class AssessmentsPage extends StatefulWidget {
  const AssessmentsPage({super.key});

  @override
  State<AssessmentsPage> createState() => _AssessmentsPageState();
}

class _AssessmentsPageState extends State<AssessmentsPage> {
  String _type = '';
  String _query = '';
  int _version = 0;

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    final r = await Future.wait([api.get('/trainer/assessments'), api.get('/trainer/clients/assessment-stats')]);
    return {'items': asList(r[0]['data']).map(asMap).toList(), 'stats': asMap(r[1]['data'])};
  }

  Future<void> _newFor({required bool onlyWithout}) async {
    final api = Session.instance.api;
    final res = await api.get(onlyWithout ? '/trainer/clients/without-assessments' : '/trainer/clients');
    if (!mounted) return;
    final clients = asList(res['data']).map(asMap).toList();
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ClientPicker(clients: clients, title: onlyWithout ? 'Klien belum punya asesmen' : 'Pilih klien'),
    );
    if (picked == null || !mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RecordProgressSheet(memberId: toNum(picked['id']).toInt(), name: pick(picked, ['name']), initialType: onlyWithout ? 'initial' : 'progress'),
    );
    if (saved == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Asesmen fitness',
    body: AsyncBody<Map<String, dynamic>>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, d, reload) {
        final stats = asMap(d['stats']);
        final all = (d['items'] as List).cast<Map<String, dynamic>>();
        final items = all.where((a) => (_type.isEmpty || str(a['assessment_type']) == _type) && (_query.isEmpty || pick(asMap(a['member']), ['name']).toLowerCase().contains(_query))).toList()
          ..sort((a, b) => str(b['assessment_date']).compareTo(str(a['assessment_date'])));
        final without = toNum(stats['clients_without_assessments']).toInt();
        final counts = asMap(stats['assessment_counts']);

        return pageList([
          _Coverage(stats: stats, counts: counts),
          if (without > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(18), border: Border.all(color: amber.withValues(alpha: .4))),
              child: Row(children: [
                const Icon(Icons.assignment_late_rounded, color: amber),
                const SizedBox(width: 10),
                Expanded(child: Text('$without klien belum punya asesmen awal', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5))),
                PillLink('Buat', icon: Icons.add_rounded, onTap: () => _newFor(onlyWithout: true)),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () => _newFor(onlyWithout: false), icon: const Icon(Icons.add_rounded), label: const Text('Asesmen baru')),
          const SizedBox(height: 14),
          TextField(onChanged: (v) => setState(() => _query = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Cari nama klien…', prefixIcon: Icon(Icons.search), isDense: true)),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in [('', 'Semua (${all.length})'), for (final e in _typeLabels.entries) if (all.any((a) => str(a['assessment_type']) == e.key)) (e.key, e.value)])
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(f.$2), selected: _type == f.$1, onSelected: (_) => setState(() => _type = f.$1))),
            ]),
          ),
          SectionTitle('Daftar asesmen (${items.length})'),
          if (items.isEmpty)
            const Panel(child: EmptyBox('Tidak ada asesmen yang cocok.', icon: Icons.assignment_outlined))
          else
            for (final a in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AssessmentCard(a, onTap: () async {
                  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AssessmentDetailPage(id: toNum(a['id']).toInt())));
                  if (mounted) setState(() => _version++);
                }),
              ),
        ]);
      },
    ),
  );
}

class _Coverage extends StatelessWidget {
  const _Coverage({required this.stats, required this.counts});
  final Map<String, dynamic> stats;
  final Map<String, dynamic> counts;

  @override
  Widget build(BuildContext context) {
    final total = toNum(stats['total_clients']).toInt();
    final done = toNum(stats['clients_with_assessments']).toInt();
    final pct = toNum(stats['assessment_percentage']).toDouble();
    return HeroCard(
      colors: const [Color(0xFF111827), Color(0xFF4338CA), Color(0xFF7C3AED)],
      child: Row(children: [
        Ring(
          value: pct / 100,
          size: 92,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${pct.round()}%', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
            const Text('cakupan', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$done dari $total klien', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            const Text('sudah punya asesmen', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5)),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in _typeLabels.entries.take(3)) GlassPill('${e.value} ${toNum(counts[e.key]).toInt()}'),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _AssessmentCard extends StatelessWidget {
  const _AssessmentCard(this.a, {required this.onTap});
  final Map<String, dynamic> a;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final member = asMap(a['member']);
    final type = str(a['assessment_type']);
    final color = _typeColor(type);
    final hint = Theme.of(context).hintColor;
    final chips = <String>[
      if (toNum(a['bmi']) > 0) 'BMI ${toNum(a['bmi'])}',
      if (toNum(a['body_fat_percentage']) > 0) 'Lemak ${toNum(a['body_fat_percentage'])}%',
      if (toNum(a['muscle_mass_percentage']) > 0) 'Otot ${toNum(a['muscle_mass_percentage'])}%',
      if (toNum(a['overall_fitness_score']) > 0) 'Skor ${toNum(a['overall_fitness_score'])}',
    ];
    return Panel(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: pick(member, ['name'], '?'), photo: member['avatar'], size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(member, ['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              Text(Fmt.date(a['assessment_date'], pattern: 'EEEE, d MMM yyyy'), style: TextStyle(fontSize: 12.5, color: hint)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
            child: Text(_typeLabel(type), style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
          ),
        ]),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final c in chips)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
                child: Text(c, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ]),
        ],
        if (pick(a, ['recommendations', 'notes']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(pick(a, ['recommendations', 'notes']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: hint, height: 1.35))),
      ]),
    );
  }
}

class _ClientPicker extends StatefulWidget {
  const _ClientPicker({required this.clients, required this.title});
  final List<Map<String, dynamic>> clients;
  final String title;

  @override
  State<_ClientPicker> createState() => _ClientPickerState();
}

class _ClientPickerState extends State<_ClientPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final items = _q.isEmpty ? widget.clients : widget.clients.where((c) => pick(c, ['name']).toLowerCase().contains(_q)).toList();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            TextField(onChanged: (v) => setState(() => _q = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Cari klien…', prefixIcon: Icon(Icons.search), isDense: true)),
            const SizedBox(height: 8),
            Flexible(
              child: items.isEmpty
                  ? const EmptyBox('Klien tidak ditemukan.', icon: Icons.group_off_outlined)
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Avatar(name: pick(items[i], ['name'], '?'), photo: items[i]['avatar'], size: 42),
                        title: Text(pick(items[i], ['name'], '-'), style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(pick(items[i], ['member_code'])),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, items[i]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One assessment in full: client, vital numbers, fitness scores, goals, notes and photos.
class AssessmentDetailPage extends StatelessWidget {
  const AssessmentDetailPage({super.key, required this.id});
  final int id;

  static String _bmiCategory(num bmi) => bmi < 18.5 ? 'Kurus' : bmi < 25 ? 'Normal' : bmi < 30 ? 'Berat berlebih' : 'Obesitas';

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Detail asesmen',
    body: AsyncBody<Map<String, dynamic>>(
      load: () async => asMap((await Session.instance.api.get('/trainer/assessments/$id'))['data']),
      builder: (context, d, reload) {
        final a = asMap(d['assessment']);
        final m = asMap(d['member']);
        final type = str(a['assessment_type']);
        final color = _typeColor(type);
        final hint = Theme.of(context).hintColor;
        final bmi = toNum(a['bmi']);
        final systolic = toNum(a['blood_pressure_systolic']);

        final tiles = <(String, String, IconData, Color)>[
          if (toNum(a['height']) > 0) ('Tinggi', '${toNum(a['height'])} cm', Icons.height_rounded, brand),
          if (toNum(a['weight']) > 0) ('Berat', '${toNum(a['weight'])} kg', Icons.monitor_weight_rounded, brand),
          if (bmi > 0) ('BMI • ${_bmiCategory(bmi)}', '$bmi', Icons.speed_rounded, emerald),
          if (toNum(a['body_fat_percentage']) > 0) ('Lemak tubuh', '${toNum(a['body_fat_percentage'])}%', Icons.opacity_rounded, amber),
          if (toNum(a['muscle_mass_percentage']) > 0) ('Massa otot', '${toNum(a['muscle_mass_percentage'])}%', Icons.fitness_center_rounded, violet),
          if (toNum(a['resting_heart_rate']) > 0) ('Detak jantung istirahat', '${toNum(a['resting_heart_rate']).toInt()} bpm', Icons.favorite_rounded, rose),
          if (systolic > 0) ('Tekanan darah', '${systolic.toInt()}/${toNum(a['blood_pressure_diastolic']).toInt()}', Icons.bloodtype_rounded, rose),
        ];
        final scores = <(String, dynamic)>[
          ('Fleksibilitas', a['flexibility_score']),
          ('Kekuatan', a['strength_score']),
          ('Daya tahan', a['endurance_score']),
          ('Keseimbangan', a['balance_score']),
          ('Skor kebugaran keseluruhan', a['overall_fitness_score']),
        ].where((e) => e.$2 != null && toNum(e.$2) > 0).toList();
        final goals = a['goals'] is List ? (a['goals'] as List).map((e) => str(e)).where((e) => e.isNotEmpty).toList() : (str(a['goals']).isEmpty ? <String>[] : [str(a['goals'])]);
        final photos = [a['front_photo'], a['side_photo'], a['back_photo']].map(resolveImage).whereType<String>().toList();

        return pageList([
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Avatar(name: pick(m, ['name'], '?'), photo: m['avatar'], size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(pick(m, ['name'], '-'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                    Text(pick(m, ['phone', 'email']), style: TextStyle(fontSize: 12.5, color: hint)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                  child: Text('Asesmen ${_typeLabel(type).toLowerCase()}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(Fmt.date(a['assessment_date'], pattern: 'EEEE, d MMM yyyy'), style: TextStyle(color: hint, fontWeight: FontWeight.w600, fontSize: 12.5))),
                StatusChip(str(a['status'])),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ClientDetailPage(client: {'id': m['id'], 'name': m['name']}))),
                icon: const Icon(Icons.person_search_rounded),
                label: const Text('Lihat profil klien'),
              ),
            ]),
          ),
          if (tiles.isNotEmpty) ...[
            const SectionTitle('Pengukuran'),
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - 10) / 2;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                for (final t in tiles)
                  SizedBox(
                    width: w,
                    child: Panel(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        IconChip(t.$3, color: t.$4, size: 36),
                        const SizedBox(height: 10),
                        Text(t.$2, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        Text(t.$1, style: TextStyle(fontSize: 11.5, color: hint, height: 1.2)),
                      ]),
                    ),
                  ),
              ]);
            }),
          ],
          for (final g in assessmentDetailGroups(asMap(a['details']))) ...[
            SectionTitle(g.$1),
            Panel(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Column(children: [
                for (var i = 0; i < g.$4.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: .6)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: g.$4[i].$2.length > 28
                        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(g.$4[i].$1, style: TextStyle(fontSize: 12, color: hint, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            Text(g.$4[i].$2, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
                          ])
                        : Row(children: [
                            Expanded(child: Text(g.$4[i].$1, style: TextStyle(fontSize: 13, color: hint, fontWeight: FontWeight.w700))),
                            const SizedBox(width: 12),
                            Flexible(child: Text(g.$4[i].$2, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w900, color: g.$3))),
                          ]),
                  ),
                ],
              ]),
            ),
          ],
          if (scores.isNotEmpty) ...[
            const SectionTitle('Skor kebugaran'),
            Panel(
              child: Column(children: [
                for (final s in scores)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))), Text('${toNum(s.$2)}', style: TextStyle(fontWeight: FontWeight.w900, color: color))]),
                      const SizedBox(height: 6),
                      SoftProgress((toNum(s.$2) / 100).toDouble(), color: color, height: 7),
                    ]),
                  ),
              ]),
            ),
          ],
          if (goals.isNotEmpty) ...[
            const SectionTitle('Tujuan'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in goals)
                Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: brand.withValues(alpha: .09), borderRadius: BorderRadius.circular(99)), child: Text(assessmentGoalLabel(g), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
            ]),
          ],
          if (str(a['notes']).isNotEmpty || str(a['recommendations']).isNotEmpty) ...[
            const SectionTitle('Catatan & rekomendasi'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (str(a['notes']).isNotEmpty) ...[Text('Catatan trainer', style: TextStyle(fontSize: 12, color: hint, fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(str(a['notes']), style: const TextStyle(height: 1.4))],
                if (str(a['notes']).isNotEmpty && str(a['recommendations']).isNotEmpty) const SizedBox(height: 12),
                if (str(a['recommendations']).isNotEmpty) ...[Text('Rekomendasi', style: TextStyle(fontSize: 12, color: hint, fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(str(a['recommendations']), style: const TextStyle(height: 1.4))],
              ]),
            ),
          ],
          if (photos.isNotEmpty) ...[
            const SectionTitle('Foto'),
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(photos[i], height: 150, width: 120, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 150, width: 120))),
              ),
            ),
          ],
        ]);
      },
    ),
  );
}
