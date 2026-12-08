import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'assessment_results_page.dart';

const _typeLabels = {
  'initial': 'Asesmen awal',
  'progress': 'Progres',
  'final': 'Asesmen akhir',
  'quarterly': 'Per kuartal',
  'annual': 'Tahunan',
};

/// Body progress, READ-ONLY for members: the numbers are recorded by their trainer.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    final r = await Future.wait([api.get('/member/progress'), api.get('/member/progress/history')]);
    return {'summary': asMap(r[0]['data']), 'history': asList(r[1]['data']).map(asMap).toList()};
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Progres Tubuh',
    body: AsyncBody<Map<String, dynamic>>(
      load: _load,
      builder: (context, d, reload) {
        final summary = asMap(d['summary']);
        final latest = asMap(summary['latest_measurement']);
        final changes = asMap(summary['changes']);
        final history = (d['history'] as List).cast<Map<String, dynamic>>();
        final hint = Theme.of(context).hintColor;

        Widget metric(String label, String key, String unit, IconData icon, Color color) {
          final v = latest[key];
          return Expanded(child: MetricTile(label: label, value: v == null ? '-' : '${toNum(v)}$unit', icon: icon, color: color));
        }

        return pageList([
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
            child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: brand, size: 20),
              SizedBox(width: 10),
              Expanded(child: Text('Data progres tubuh dicatat oleh trainer kamu saat asesmen. Kamu hanya bisa melihatnya di sini.', style: TextStyle(fontSize: 13, height: 1.4))),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AssessmentResultsPage())),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const IconChip(Icons.assignment_turned_in_rounded, color: emerald, size: 42, filled: true),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hasil asesmen lengkap', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                  SizedBox(height: 2),
                  Text('Pengukuran, level kebugaran, gaya hidup, dan rekomendasi trainer.', style: TextStyle(fontSize: 12.5, height: 1.3)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: hint),
            ]),
          ),
          if (latest.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(children: [
              metric('Berat', 'weight', ' kg', Icons.monitor_weight_rounded, brand),
              const SizedBox(width: 10),
              metric('BMI', 'bmi', '', Icons.speed_rounded, emerald),
              const SizedBox(width: 10),
              metric('Lemak tubuh', 'body_fat_percentage', '%', Icons.opacity_rounded, amber),
            ]),
            if (changes['weight'] != null && toNum(changes['weight']) != 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Berat ${toNum(changes['weight']) < 0 ? 'turun' : 'naik'} ${toNum(changes['weight']).abs()} kg sejak pengukuran pertama.',
                  style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
          ],
          SectionTitle('Riwayat (${history.length})'),
          if (history.isEmpty)
            const Panel(child: EmptyBox('Belum ada data progres.\nTrainer akan mencatatnya saat asesmen.', icon: Icons.monitor_weight_outlined))
          else
            for (final m in history) Padding(padding: const EdgeInsets.only(bottom: 10), child: _RecordCard(m)),
        ]);
      },
    ),
  );
}

class _RecordCard extends StatelessWidget {
  const _RecordCard(this.m);
  final Map<String, dynamic> m;

  static const _metrics = {
    'weight': ['Berat', ' kg'], 'height': ['Tinggi', ' cm'], 'bmi': ['BMI', ''], 'body_fat_percentage': ['Lemak', '%'],
    'muscle_mass_percentage': ['Otot', '%'], 'chest': ['Dada', ' cm'], 'waist': ['Pinggang', ' cm'], 'hips': ['Pinggul', ' cm'],
    'arms': ['Lengan', ' cm'], 'thighs': ['Paha', ' cm'],
  };

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final photos = asList(m['photos']).map((p) => resolveImage(p)).whereType<String>().toList();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(Fmt.date(m['date'], pattern: 'EEEE, d MMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w900))),
          if (_typeLabels[str(m['type'])] != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: violet.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
              child: Text(_typeLabels[str(m['type'])]!, style: const TextStyle(color: violet, fontWeight: FontWeight.w800, fontSize: 11.5)),
            ),
        ]),
        if (str(m['trainer_name']).isNotEmpty) Text('Oleh ${str(m['trainer_name'])}', style: TextStyle(color: hint, fontSize: 12.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _metrics.entries)
            if (m[e.key] != null && toNum(m[e.key]) > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
                child: Text('${e.value[0]} ${toNum(m[e.key])}${e.value[1]}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
        ]),
        if (str(m['notes']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(str(m['notes']), style: const TextStyle(fontSize: 13, height: 1.4))),
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              for (final url in photos.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(url, height: 72, width: 72, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 72, width: 72))),
                ),
            ]),
          ),
      ]),
    );
  }
}
