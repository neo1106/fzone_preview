import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../trainer/assessment_sheet.dart' show BmiScaleCard, assessmentDetailGroups, assessmentGoalLabel, assessmentLevels, bmiCategory;
import '../ui/kit.dart';
import '../ui/modern.dart';

const _typeLabels = {'initial': 'Asesmen awal', 'progress': 'Progres', 'final': 'Asesmen akhir', 'quarterly': 'Per kuartal', 'annual': 'Tahunan'};
const _typeColors = {'initial': brand, 'progress': emerald, 'final': violet, 'quarterly': amber, 'annual': cyan};
const _typeGradients = {
  'initial': [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
  'progress': [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)],
  'final': [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFC026D3)],
  'quarterly': [Color(0xFF7C2D12), Color(0xFFEA580C), Color(0xFFF59E0B)],
  'annual': [Color(0xFF164E63), Color(0xFF0891B2), Color(0xFF67E8F9)],
};

String _typeLabel(String t) => _typeLabels[t] ?? 'Asesmen';
Color _typeColor(String t) => _typeColors[t] ?? brand;
List<Color> _typeGradient(String t) => _typeGradients[t] ?? _typeGradients['initial']!;

String _num(dynamic v) {
  final n = toNum(v);
  return n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1);
}

String _signed(double v, {String unit = ''}) {
  final u = unit.isEmpty ? '' : ' $unit';
  if (v.abs() < .005) return 'Tetap';
  return '${v > 0 ? '+' : '−'}${_num(v.abs())}$u';
}

// ---------------------------------------------------------------------------------------------- list

/// Member: the assessments the trainer recorded, as a fitness journey: trend, latest result and a timeline.
class AssessmentResultsPage extends StatelessWidget {
  const AssessmentResultsPage({super.key});

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Hasil Asesmen',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: () async => asList((await Session.instance.api.get('/member/assessments/results'))['data']).map(asMap).toList(),
      builder: (context, items, reload) {
        if (items.isEmpty) return pageList([const _EmptyResults()]);
        void open(Map<String, dynamic> a) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AssessmentResultDetailPage(id: toNum(a['id']).toInt())));

        return pageList([
          _Journey(items, onTap: () => open(items.first)),
          SectionTitle('Riwayat asesmen (${items.length})'),
          for (var i = 0; i < items.length; i++)
            _TimelineItem(
              items[i],
              previous: i + 1 < items.length ? items[i + 1] : null,
              first: i == 0,
              last: i == items.length - 1,
              onTap: () => open(items[i]),
            ),
        ]);
      },
    ),
  );
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Panel(
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 30),
      child: Column(children: [
        const IconChip(Icons.assignment_turned_in_rounded, color: emerald, size: 68, filled: true),
        const SizedBox(height: 18),
        const Text('Belum ada hasil asesmen', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.3)),
        const SizedBox(height: 6),
        Text('Asesmen dilakukan oleh trainer kamu. Setelah selesai, hasilnya langsung muncul di sini: pengukuran tubuh, level kebugaran, dan rekomendasi.', textAlign: TextAlign.center, style: TextStyle(color: hint, fontSize: 13, height: 1.45)),
      ]),
    );
  }
}

/// Hero of the list: weight trend across all assessments, and what changed since the first one.
class _Journey extends StatelessWidget {
  const _Journey(this.items, {required this.onTap});
  final List<Map<String, dynamic>> items; // newest first
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latest = items.first;
    final oldest = items.last;
    final weights = [for (final a in items.reversed) if (toNum(a['weight']) > 0) toNum(a['weight']).toDouble()];
    final bmi = toNum(latest['bmi']).toDouble();
    final cat = bmi > 0 ? bmiCategory(bmi) : null;
    final delta = weights.length >= 2 ? weights.last - weights.first : null;

    return HeroCard(
      colors: _typeGradient(str(latest['assessment_type'])),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          const GlassPill('Perjalanan kebugaranmu', icon: Icons.insights_rounded),
          GlassPill('${items.length} asesmen', icon: Icons.assignment_turned_in_rounded),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Berat terakhir', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(toNum(latest['weight']) > 0 ? _num(latest['weight']) : '-', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1.5)),
                const Padding(padding: EdgeInsets.only(left: 5, bottom: 6), child: Text('kg', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 15))),
              ]),
              if (delta != null) ...[
                const SizedBox(height: 8),
                _DeltaPill(delta, 'kg', since: _shortDate(oldest['assessment_date'])),
              ],
            ]),
          ),
          if (bmi > 0) _BmiRing(bmi: bmi, size: 92),
        ]),
        const SizedBox(height: 14),
        if (weights.length >= 2)
          SizedBox(height: 70, child: CustomPaint(size: Size.infinite, painter: _TrendPainter(weights)))
        else
          Text('Tren berat tampil setelah ada minimal dua asesmen.', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(cat == null ? 'Terakhir ${_shortDate(latest['assessment_date'])}' : 'Terakhir ${_shortDate(latest['assessment_date'])} • ${cat.$1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
          PillLink('Lihat detail', onDark: true, onTap: onTap),
        ]),
      ]),
    );
  }
}

String _date(dynamic v, {String pattern = 'd MMM yyyy'}) => Fmt.date(v, pattern: pattern);
String _shortDate(dynamic v) => Fmt.date(v, pattern: 'd MMM');

/// "−3.5 kg sejak 1 Sep": green when the change is a drop, neutral glass otherwise (weight has no universal "good" direction).
class _DeltaPill extends StatelessWidget {
  const _DeltaPill(this.delta, this.unit, {this.since});
  final double delta;
  final String unit;
  final String? since;

  @override
  Widget build(BuildContext context) {
    final same = delta.abs() < .005;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(same ? Icons.remove_rounded : (delta > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded), size: 16, color: Colors.white),
        const SizedBox(width: 5),
        Flexible(child: Text(same ? 'Tetap sejak ${since ?? 'awal'}' : '${_signed(delta, unit: unit)}${since == null ? '' : ' sejak $since'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
      ]),
    );
  }
}

/// BMI as a ring: the fill follows the 15–35 scale, the centre shows the value, the caption the category.
class _BmiRing extends StatelessWidget {
  const _BmiRing({required this.bmi, required this.size});
  final double bmi;
  final double size;

  @override
  Widget build(BuildContext context) => Ring(
    value: ((bmi - 15) / 20).clamp(0.0, 1.0),
    size: size,
    stroke: 8,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(bmi.toStringAsFixed(1), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 2),
      const Text('BMI', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: .5)),
    ]),
  );
}

/// Smooth line with a soft fill under it and a highlighted last point.
class _TrendPainter extends CustomPainter {
  _TrendPainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo) < .5 ? 1.0 : (hi - lo);
    const padTop = 8.0, padBottom = 8.0, padX = 6.0;
    Offset at(int i) => Offset(
      padX + (size.width - padX * 2) * i / (values.length - 1),
      padTop + (size.height - padTop - padBottom) * (1 - (values[i] - lo) / span),
    );

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final p = at(i - 1), c = at(i);
      final mid = (p.dx + c.dx) / 2;
      line.cubicTo(mid, p.dy, mid, c.dy, c.dx, c.dy);
    }
    final fill = Path.from(line)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .30), Colors.white.withValues(alpha: 0)]).createShader(Offset.zero & size));
    canvas.drawPath(line, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round);
    for (var i = 0; i < values.length - 1; i++) {
      canvas.drawCircle(at(i), 3.2, Paint()..color = Colors.white.withValues(alpha: .9));
    }
    final end = at(values.length - 1);
    canvas.drawCircle(end, 8, Paint()..color = Colors.white.withValues(alpha: .28));
    canvas.drawCircle(end, 4.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.values != values;
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem(this.a, {required this.previous, required this.first, required this.last, required this.onTap});
  final Map<String, dynamic> a;
  final Map<String, dynamic>? previous;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final type = str(a['assessment_type']);
    final color = _typeColor(type);
    final bmi = toNum(a['bmi']).toDouble();
    final cat = bmi > 0 ? bmiCategory(bmi) : null;
    final weight = toNum(a['weight']).toDouble();
    final prevWeight = previous == null ? 0.0 : toNum(previous!['weight']).toDouble();
    final delta = weight > 0 && prevWeight > 0 ? weight - prevWeight : null;
    final feedback = str(a['feedback']);

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: Column(children: [
            Container(width: 2, height: 20, color: first ? Colors.transparent : hint.withValues(alpha: .25)),
            Container(
              height: 16,
              width: 16,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 3), boxShadow: [BoxShadow(color: color.withValues(alpha: .4), blurRadius: 8)]),
            ),
            Expanded(child: Container(width: 2, color: last ? Colors.transparent : hint.withValues(alpha: .25))),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              onTap: onTap,
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(_date(a['assessment_date'], pattern: 'd MMMM yyyy'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
                  Icon(Icons.chevron_right_rounded, color: hint),
                ]),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _Tag(_typeLabel(type), color),
                  if (pick(a, ['trainer_name']).isNotEmpty) Text('oleh ${pick(a, ['trainer_name'])}', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  if (weight > 0) Expanded(child: _Stat('${_num(weight)} kg', 'Berat', delta: delta)),
                  if (bmi > 0) Expanded(child: _Stat(bmi.toStringAsFixed(1), 'BMI • ${cat!.$1}', accent: cat.$2)),
                ]),
                if (feedback.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: emerald.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.tips_and_updates_rounded, size: 16, color: emerald),
                      const SizedBox(width: 8),
                      Expanded(child: Text(feedback, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.delta, this.accent});
  final String value;
  final String label;
  final double? delta;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Flexible(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.3, color: accent))),
        if (delta != null && delta!.abs() >= .005) ...[
          const SizedBox(width: 6),
          Icon(delta! > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 14, color: hint),
          Text(_num(delta!.abs()), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: hint)),
        ],
      ]),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: hint, fontWeight: FontWeight.w600)),
    ]);
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
  );
}

// ---------------------------------------------------------------------------------------------- detail

/// Whether a drop in this measurement is good news (fat, waist, resting heart rate) or a rise is (muscle).
/// Weight and BMI depend on the person's goal, so they are shown without a verdict.
const _lowerIsBetter = {'body_fat_percentage', 'waist_circumference', 'resting_heart_rate'};
const _higherIsBetter = {'muscle_mass_percentage'};

const _changeLabels = {
  'weight': ('Berat', 'kg', Icons.monitor_weight_rounded),
  'bmi': ('BMI', '', Icons.speed_rounded),
  'body_fat_percentage': ('Lemak tubuh', '%', Icons.opacity_rounded),
  'muscle_mass_percentage': ('Massa otot', '%', Icons.fitness_center_rounded),
  'waist_circumference': ('Lingkar pinggang', 'cm', Icons.straighten_rounded),
  'hip_circumference': ('Lingkar pinggul', 'cm', Icons.straighten_rounded),
  'resting_heart_rate': ('Detak jantung', 'bpm', Icons.favorite_rounded),
};

/// One assessment in full. The trainer's private notes are never sent to the member.
class AssessmentResultDetailPage extends StatelessWidget {
  const AssessmentResultDetailPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Detail Asesmen',
    body: AsyncBody<Map<String, dynamic>>(
      load: () async => asMap((await Session.instance.api.get('/member/assessments/results/$id'))['data']),
      builder: (context, d, reload) => pageList(_sections(context, d)),
    ),
  );

  List<Widget> _sections(BuildContext context, Map<String, dynamic> d) {
    final type = str(d['assessment_type']);
    final trainer = asMap(d['trainer']);
    final m = asMap(d['body_metrics']);
    final details = asMap(d['details']);
    final height = toNum(m['height']).toDouble();
    final bmi = toNum(m['bmi']).toDouble();
    final changes = asMap(d['changes']);
    final goals = asList(d['goals']).map((e) => str(e)).where((e) => e.isNotEmpty).toList();
    final levels = assessmentLevels(details);
    final groups = assessmentDetailGroups(details).where((g) => g.$1 != 'Target berikutnya').toList();
    final recommendations = str(d['recommendations']);
    final strengths = str(d['strengths']);
    final improve = str(d['areas_for_improvement']);
    final next = Fmt.parse(details['next_assessment_date']);
    final nextDays = next == null ? null : DateUtils.dateOnly(next).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    final nextGoal = str(details['specific_goals']);

    final systolic = toNum(m['blood_pressure_systolic']);
    final diastolic = toNum(m['blood_pressure_diastolic']);
    final hr = toNum(m['resting_heart_rate']);

    final tiles = <_Metric>[
      if (height > 0) _Metric('Tinggi', _num(height), 'cm', Icons.height_rounded, brand),
      if (toNum(m['body_fat_percentage']) > 0) _Metric('Lemak tubuh', _num(m['body_fat_percentage']), '%', Icons.opacity_rounded, amber),
      if (toNum(m['muscle_mass_percentage']) > 0) _Metric('Massa otot', _num(m['muscle_mass_percentage']), '%', Icons.fitness_center_rounded, violet),
      if (hr > 0) _Metric('Detak jantung istirahat', '${hr.toInt()}', 'bpm', Icons.favorite_rounded, rose, verdict: hr < 60 ? ('Atletis', emerald) : (hr <= 100 ? ('Normal', emerald) : ('Tinggi', amber))),
      if (systolic > 0) _Metric('Tekanan darah', '${systolic.toInt()}/${diastolic.toInt()}', 'mmHg', Icons.bloodtype_rounded, rose, verdict: _bloodPressure(systolic.toDouble(), diastolic.toDouble())),
    ];

    return [
      _DetailHero(type: type, date: d['assessment_date'], trainer: trainer, weight: toNum(m['weight']).toDouble(), bmi: bmi, changes: changes),
      if (next != null && nextDays != null && nextDays >= 0) ...[const SizedBox(height: 12), _NextBanner(date: next, days: nextDays, goal: nextGoal)],
      if (bmi > 0 && height > 0) ...[const SectionTitle('Indeks massa tubuh'), BmiScaleCard(bmi: bmi, heightCm: height)],
      if (tiles.isNotEmpty) ...[
        const SectionTitle('Ringkasan tubuh'),
        _Grid([for (final t in tiles) _MetricTile(t)]),
      ],
      if (changes.isNotEmpty) ...[
        const SectionTitle('Perubahan dari asesmen sebelumnya'),
        _Grid([
          for (final e in _changeLabels.entries)
            if (changes[e.key] != null) _ChangeTile(label: e.value.$1, unit: e.value.$2, icon: e.value.$3, change: asMap(changes[e.key]), good: _lowerIsBetter.contains(e.key) ? false : (_higherIsBetter.contains(e.key) ? true : null)),
        ]),
      ],
      if (levels.isNotEmpty) ...[
        const SectionTitle('Level kebugaran'),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(children: [for (var i = 0; i < levels.length; i++) _LevelMeter(levels[i], color: [emerald, cyan, violet, amber][i % 4], divider: i > 0)]),
        ),
      ],
      for (final g in groups) ..._group(context, g),
      if (goals.isNotEmpty) ...[
        const SectionTitle('Tujuan kamu'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in goals)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(gradient: LinearGradient(colors: [brand.withValues(alpha: .14), violet.withValues(alpha: .12)]), borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.flag_rounded, size: 15, color: brand), const SizedBox(width: 6), Text(assessmentGoalLabel(g), style: const TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 12.5))]),
            ),
        ]),
      ],
      if (recommendations.isNotEmpty || strengths.isNotEmpty || improve.isNotEmpty) ...[
        const SectionTitle('Dari trainer'),
        _TrainerCard(trainer: trainer, recommendations: recommendations, strengths: strengths, improve: improve),
      ],
    ];
  }

  (String, Color) _bloodPressure(double s, double d) {
    if (s < 90 || d < 60) return ('Rendah', cyan);
    if (s < 120 && d < 80) return ('Normal', emerald);
    if (s < 130 && d < 80) return ('Meningkat', amber);
    if (s < 140 && d < 90) return ('Hipertensi 1', const Color(0xFFEA580C));
    return ('Hipertensi 2', rose);
  }

  /// A recorded group as tiles (short values) and note cards (long text).
  List<Widget> _group(BuildContext context, (String, IconData, Color, List<(String, String)>) g) {
    // The fitness levels are drawn as meters above, not repeated here.
    final rows = g.$1 == 'Kebugaran' ? g.$4.where((r) => !r.$1.startsWith('Level ')).toList() : g.$4;
    if (rows.isEmpty) return const [];
    final short = rows.where((r) => r.$2.length <= 28).toList();
    final long = rows.where((r) => r.$2.length > 28).toList();
    return [
      SectionTitle(g.$1),
      if (short.isNotEmpty) _Grid([for (final r in short) _InfoTile(r.$1, r.$2, g.$3)]),
      if (long.isNotEmpty) ...[
        if (short.isNotEmpty) const SizedBox(height: 10),
        for (final r in long) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Note(r.$1, r.$2, g.$2, g.$3)),
      ],
    ];
  }
}

// ---------------------------------------------------------------------------------------------- detail widgets

class _Metric {
  const _Metric(this.label, this.value, this.unit, this.icon, this.color, {this.verdict});
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;
  final (String, Color)? verdict;
}

/// Two columns that stay aligned: each child gets half the width.
class _Grid extends StatelessWidget {
  const _Grid(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final w = (c.maxWidth - 10) / 2;
    return Wrap(spacing: 10, runSpacing: 10, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
  });
}

class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.type, required this.date, required this.trainer, required this.weight, required this.bmi, required this.changes});
  final String type;
  final dynamic date;
  final Map<String, dynamic> trainer;
  final double weight;
  final double bmi;
  final Map<String, dynamic> changes;

  @override
  Widget build(BuildContext context) {
    final cat = bmi > 0 ? bmiCategory(bmi) : null;
    final headline = [
      for (final k in ['weight', 'body_fat_percentage', 'waist_circumference'])
        if (changes[k] != null) (k, toNum(asMap(changes[k])['delta']).toDouble()),
    ];
    const shortLabels = {'weight': ('Berat', 'kg'), 'body_fat_percentage': ('Lemak', '%'), 'waist_circumference': ('Pinggang', 'cm')};

    return HeroCard(
      colors: _typeGradient(type),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          GlassPill(_typeLabel(type), icon: Icons.assignment_turned_in_rounded),
          GlassPill(_date(date), icon: Icons.event_rounded),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Avatar(name: pick(trainer, ['name'], 'T'), photo: trainer['photo'], size: 42),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Dinilai oleh', style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
              Text(pick(trainer, ['name'], 'Trainer'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(weight > 0 ? _num(weight) : '-', style: const TextStyle(color: Colors.white, fontSize: 46, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1.5)),
                const Padding(padding: EdgeInsets.only(left: 5, bottom: 7), child: Text('kg', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 15))),
              ]),
              const SizedBox(height: 4),
              Text(cat == null ? 'Berat badan' : 'Berat • ${cat.$1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
          if (bmi > 0) _BmiRing(bmi: bmi, size: 96),
        ]),
        if (headline.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            for (var i = 0; i < headline.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _HeroDelta(shortLabels[headline[i].$1]!.$1, headline[i].$2, shortLabels[headline[i].$1]!.$2)),
            ],
          ]),
        ],
      ]),
    );
  }
}

class _HeroDelta extends StatelessWidget {
  const _HeroDelta(this.label, this.delta, this.unit);
  final String label;
  final double delta;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final same = delta.abs() < .005;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Row(children: [
          Icon(same ? Icons.remove_rounded : (delta > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded), size: 15, color: Colors.white),
          const SizedBox(width: 3),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(same ? 'Tetap' : '${_num(delta.abs())} $unit', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)))),
        ]),
      ]),
    );
  }
}

class _NextBanner extends StatelessWidget {
  const _NextBanner({required this.date, required this.days, required this.goal});
  final DateTime date;
  final int days;
  final String goal;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(gradient: LinearGradient(colors: [cyan.withValues(alpha: .16), brand.withValues(alpha: .10)]), borderRadius: BorderRadius.circular(18), border: Border.all(color: cyan.withValues(alpha: .35))),
      child: Row(children: [
        const IconChip(Icons.event_available_rounded, color: cyan, size: 42, filled: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(days == 0 ? 'Asesmen berikutnya hari ini' : 'Asesmen berikutnya $days hari lagi', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            Text(goal.isEmpty ? _date(date.toIso8601String(), pattern: 'EEEE, d MMM yyyy') : '${_date(date.toIso8601String(), pattern: 'd MMM yyyy')} • $goal', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12.5, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile(this.m);
  final _Metric m;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        IconChip(m.icon, color: m.color, size: 36),
        if (m.verdict != null) ...[const Spacer(), _Tag(m.verdict!.$1, m.verdict!.$2)],
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Flexible(child: Text(m.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1, letterSpacing: -.5))),
        const SizedBox(width: 4),
        Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(m.unit, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor))),
      ]),
      const SizedBox(height: 4),
      Text(m.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor, height: 1.2, fontWeight: FontWeight.w600)),
    ]),
  );
}

class _ChangeTile extends StatelessWidget {
  const _ChangeTile({required this.label, required this.unit, required this.icon, required this.change, required this.good});
  final String label;
  final String unit;
  final IconData icon;
  final Map<String, dynamic> change;

  /// true: a rise is good; false: a drop is good; null: no verdict.
  final bool? good;

  @override
  Widget build(BuildContext context) {
    final delta = toNum(change['delta']).toDouble();
    final hint = Theme.of(context).hintColor;
    final same = delta.abs() < .005;
    final up = delta > 0;
    final better = good == null || same ? null : (up == good);
    final color = same || better == null ? hint : (better ? emerald : rose);
    final u = unit.isEmpty ? '' : ' $unit';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: hint))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Container(
            height: 28,
            width: 28,
            decoration: BoxDecoration(color: color.withValues(alpha: .15), shape: BoxShape.circle),
            child: Icon(same ? Icons.remove_rounded : (up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded), size: 17, color: color),
          ),
          const SizedBox(width: 8),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_signed(delta, unit: unit), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color, letterSpacing: -.3)))),
        ]),
        const SizedBox(height: 8),
        Text('${_num(change['from'])}$u → ${_num(change['to'])}$u', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: hint, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// A fitness level on its scale: segments up to the level are filled.
class _LevelMeter extends StatelessWidget {
  const _LevelMeter(this.level, {required this.color, required this.divider});
  final (String, String, int, int) level; // label, text, position, size
  final Color color;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Column(children: [
      if (divider) Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: .6)),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(level.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
            Text(level.$2, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 13.5)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 1; i <= level.$4; i++)
              Expanded(child: Container(height: 8, margin: EdgeInsets.only(right: i == level.$4 ? 0 : 4), decoration: BoxDecoration(color: i <= level.$3 ? color : hint.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)))),
          ]),
        ]),
      ),
    ]);
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color, letterSpacing: -.2)),
      const SizedBox(height: 3),
      Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor, fontWeight: FontWeight.w700, height: 1.2)),
    ]),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.title, this.text, this.icon, this.color);
  final String title;
  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      IconChip(icon, color: color, size: 38),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
        ]),
      ),
    ]),
  );
}

/// What the trainer wants the member to know, shown as a message from the trainer.
class _TrainerCard extends StatelessWidget {
  const _TrainerCard({required this.trainer, required this.recommendations, required this.strengths, required this.improve});
  final Map<String, dynamic> trainer;
  final String recommendations;
  final String strengths;
  final String improve;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    Widget block(IconData icon, String title, String text, Color color) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 30, width: 30, decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 17, color: color)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
          ]),
        ),
      ]),
    );

    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: pick(trainer, ['name'], 'T'), photo: trainer['photo'], size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(trainer, ['name'], 'Trainer'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
              Text('Pesan untuk kamu', style: TextStyle(color: hint, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        if (recommendations.isNotEmpty) block(Icons.tips_and_updates_rounded, 'Rekomendasi', recommendations, emerald),
        if (strengths.isNotEmpty) block(Icons.thumb_up_alt_rounded, 'Kekuatan', strengths, brand),
        if (improve.isNotEmpty) block(Icons.trending_up_rounded, 'Perlu ditingkatkan', improve, amber),
      ]),
    );
  }
}
