import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'assessment_sheet.dart';

export 'assessment_sheet.dart' show RecordProgressSheet;

const _typeLabels = {
  'initial': 'Asesmen awal',
  'progress': 'Progres',
  'final': 'Asesmen akhir',
  'quarterly': 'Per kuartal',
  'annual': 'Tahunan',
};

/// Trainer: pick a client, see their body progress and record a new measurement.
class TrainerProgressPage extends StatelessWidget {
  const TrainerProgressPage({super.key});

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Progres Klien',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: () async => asList((await Session.instance.api.get('/trainer/clients'))['data']).map(asMap).toList(),
      builder: (context, clients, reload) {
        if (clients.isEmpty) return pageList(const [EmptyBox('Belum ada klien.', icon: Icons.groups_outlined)]);
        final hint = Theme.of(context).hintColor;
        return pageList([
          for (final c in clients)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ClientProgressPage(client: c)));
                  reload();
                },
                child: Row(children: [
                  Avatar(name: pick(c, ['name'], '?'), photo: c['avatar'] ?? c['photo']),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(pick(c, ['name'], '-'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(
                        asMap(c['latest_assessment']).isEmpty
                            ? 'Belum ada asesmen'
                            : 'Terakhir ${Fmt.date(asMap(c['latest_assessment'])['assessment_date'])}',
                        style: TextStyle(fontSize: 12.5, color: hint),
                      ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right),
                ]),
              ),
            ),
        ]);
      },
    ),
  );
}

class ClientProgressPage extends StatefulWidget {
  const ClientProgressPage({super.key, required this.client});
  final Map<String, dynamic> client;

  @override
  State<ClientProgressPage> createState() => _ClientProgressPageState();
}

class _ClientProgressPageState extends State<ClientProgressPage> {
  int _version = 0;

  int get _id => toNum(widget.client['id']).toInt();

  Future<void> _add() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RecordProgressSheet(memberId: _id, name: pick(widget.client, ['name'])),
    );
    if (saved == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: pick(widget.client, ['name'], 'Klien'),
    body: AsyncBody<List<Map<String, dynamic>>>(
      key: ValueKey(_version),
      load: () async {
        final res = await Session.instance.api.get('/trainer/assessments/members/$_id/history');
        return asList(asMap(res['data'])['assessments']).map(asMap).toList();
      },
      builder: (context, items, reload) {
        final hint = Theme.of(context).hintColor;
        return pageList([
          FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Catat progres tubuh')),
          SectionTitle('Riwayat (${items.length})'),
          if (items.isEmpty)
            const Panel(child: EmptyBox('Belum ada catatan untuk klien ini.', icon: Icons.monitor_weight_outlined))
          else
            for (final a in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(Fmt.date(a['assessment_date'], pattern: 'EEEE, d MMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w900))),
                      Text(_typeLabels[str(a['assessment_type'])] ?? str(a['assessment_type']), style: TextStyle(color: hint, fontWeight: FontWeight.w700, fontSize: 12)),
                    ]),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final e in const {'weight': ['Berat', ' kg'], 'bmi': ['BMI', ''], 'body_fat_percentage': ['Lemak', '%'], 'overall_fitness_score': ['Skor', '']}.entries)
                        if (a[e.key] != null && toNum(a[e.key]) > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
                            child: Text('${e.value[0]} ${toNum(a[e.key])}${e.value[1]}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          ),
                    ]),
                  ]),
                ),
              ),
        ]);
      },
    ),
  );
}
