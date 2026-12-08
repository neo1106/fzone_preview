import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Assessment types the API accepts, with a short label for the type chips.
const _types = {'initial': 'Awal', 'progress': 'Progres', 'final': 'Akhir', 'quarterly': 'Kuartal', 'annual': 'Tahunan'};

/// One numeric input: API key, label, unit and whether it is a whole number.
class _Num {
  const _Num(this.key, this.label, this.unit, {this.integer = false, this.signed = false});
  final String key;
  final String label;
  final String unit;
  final bool integer;
  final bool signed;
}

const _composition = [
  _Num('body_fat_percentage', 'Lemak tubuh', '%'),
  _Num('muscle_mass_percentage', 'Massa otot', '%'),
  _Num('visceral_fat_level', 'Lemak visceral', 'level'),
  _Num('metabolic_age', 'Usia metabolik', 'thn'),
];
const _vitals = [
  _Num('resting_heart_rate', 'Detak istirahat', 'bpm', integer: true),
  _Num('vo2_max', 'VO₂ max', 'ml/kg/mnt'),
  _Num('blood_pressure_systolic', 'Tekanan darah atas', 'mmHg', integer: true),
  _Num('blood_pressure_diastolic', 'Tekanan darah bawah', 'mmHg', integer: true),
];
const _girth = [
  _Num('neck_circumference', 'Leher', 'cm'),
  _Num('chest_circumference', 'Dada', 'cm'),
  _Num('waist_circumference', 'Pinggang', 'cm'),
  _Num('hip_circumference', 'Pinggul', 'cm'),
  _Num('left_arm_circumference', 'Lengan kiri', 'cm'),
  _Num('right_arm_circumference', 'Lengan kanan', 'cm'),
  _Num('left_thigh_circumference', 'Paha kiri', 'cm'),
  _Num('right_thigh_circumference', 'Paha kanan', 'cm'),
  _Num('left_calf_circumference', 'Betis kiri', 'cm'),
  _Num('right_calf_circumference', 'Betis kanan', 'cm'),
];
const _strength = [
  _Num('push_ups_max', 'Push-up maksimal', 'kali', integer: true),
  _Num('sit_ups_max', 'Sit-up maksimal', 'kali', integer: true),
  _Num('plank_max_time', 'Plank', 'detik', integer: true),
  _Num('grip_strength_left', 'Genggam kiri', 'kg'),
  _Num('grip_strength_right', 'Genggam kanan', 'kg'),
];
const _flexBalance = [
  _Num('sit_and_reach', 'Sit & reach', 'cm', signed: true),
  _Num('balance_score', 'Keseimbangan', '0–100', integer: true),
  _Num('single_leg_stand_left', 'Satu kaki kiri', 'detik', integer: true),
  _Num('single_leg_stand_right', 'Satu kaki kanan', 'detik', integer: true),
];
const _lifestyleNum = [
  _Num('sleep_hours_per_night', 'Jam tidur', 'jam', integer: true),
  _Num('alcohol_units_per_week', 'Alkohol / minggu', 'unit', integer: true),
];

const _allNumeric = [..._composition, ..._vitals, ..._girth, ..._strength, ..._flexBalance, ..._lifestyleNum, _Num('age', 'Usia', 'thn', integer: true)];

const _quality = {'poor': 'Buruk', 'fair': 'Cukup', 'good': 'Baik', 'excellent': 'Sangat baik'};
const _fourLevels = {'low': 'Rendah', 'moderate': 'Sedang', 'high': 'Tinggi', 'very_high': 'Sangat tinggi'};

const _choices = <String, Map<String, String>>{
  'gender': {'male': 'Pria', 'female': 'Wanita', 'other': 'Lainnya'},
  'strength_level': {'beginner': 'Pemula', 'novice': 'Dasar', 'intermediate': 'Menengah', 'advanced': 'Mahir', 'elite': 'Elit'},
  'cardio_fitness_level': {'poor': 'Buruk', 'fair': 'Cukup', 'good': 'Baik', 'excellent': 'Sangat baik', 'superior': 'Unggul'},
  'flexibility_level': {'poor': 'Buruk', 'below_average': 'Di bawah rata-rata', 'average': 'Rata-rata', 'above_average': 'Di atas rata-rata', 'excellent': 'Sangat baik'},
  'balance_level': _quality,
  'activity_level': {'sedentary': 'Tidak aktif', 'lightly_active': 'Ringan', 'moderately_active': 'Sedang', 'very_active': 'Aktif', 'extremely_active': 'Sangat aktif'},
  'sleep_quality': _quality,
  'nutrition_quality': _quality,
  'stress_level': _fourLevels,
  'motivation_level': _fourLevels,
};

const _goals = {
  'weight_loss': 'Turun berat badan',
  'muscle_gain': 'Tambah massa otot',
  'strength': 'Kekuatan',
  'endurance': 'Daya tahan',
  'flexibility': 'Kelenturan',
  'balance': 'Keseimbangan',
  'sports_performance': 'Performa olahraga',
  'general_health': 'Kesehatan umum',
};

const _texts = ['health_conditions', 'injuries_history', 'medications', 'exercise_history', 'specific_goals', 'trainer_notes', 'recommendations', 'next_assessment_goals'];

/// Fitness levels (strength, cardio, flexibility, balance) with where the value sits on its scale:
/// (label, level text, 1-based position, number of levels). Only the ones that were recorded.
List<(String, String, int, int)> assessmentLevels(Map<String, dynamic> d) {
  const keys = [('strength_level', 'Kekuatan'), ('cardio_fitness_level', 'Kardio'), ('flexibility_level', 'Kelenturan'), ('balance_level', 'Keseimbangan')];
  final out = <(String, String, int, int)>[];
  for (final k in keys) {
    final scale = _choices[k.$1];
    final value = str(d[k.$1]);
    if (scale == null || value.isEmpty) continue;
    final index = scale.keys.toList().indexOf(value);
    if (index < 0) continue;
    out.add((k.$2, scale[value] ?? value, index + 1, scale.length));
  }
  return out;
}

/// Indonesian label of a stored goal key ("weight_loss" → "Turun berat badan").
String assessmentGoalLabel(String key) => _goals[key] ?? key;

/// The recorded extra data of one assessment (`details` of the API) grouped for display:
/// (title, icon, colour, rows of label / value). Empty groups are left out.
List<(String, IconData, Color, List<(String, String)>)> assessmentDetailGroups(Map<String, dynamic> d) {
  String number(dynamic v) {
    final n = toNum(v);
    return n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1);
  }

  (String, String)? numeric(_Num f) => d[f.key] == null ? null : (f.label, '${number(d[f.key])} ${f.unit}'.trim());
  (String, String)? choice(String key, String label) => d[key] == null ? null : (label, _choices[key]?[str(d[key])] ?? str(d[key]));
  (String, String)? text(String key, String label) => str(d[key]).isEmpty ? null : (label, str(d[key]));

  const hidden = {'body_fat_percentage', 'muscle_mass_percentage', 'resting_heart_rate', 'blood_pressure_systolic', 'blood_pressure_diastolic'};
  List<(String, String)> rows(Iterable<(String, String)?> items) => items.whereType<(String, String)>().toList();

  final groups = <(String, IconData, Color, List<(String, String)>)>[
    ('Komposisi & vital', Icons.monitor_heart_rounded, rose, rows([for (final f in [..._composition, ..._vitals]) if (!hidden.contains(f.key)) numeric(f)])),
    ('Lingkar tubuh', Icons.accessibility_new_rounded, violet, rows([for (final f in _girth) numeric(f)])),
    ('Kebugaran', Icons.fitness_center_rounded, emerald, rows([
      for (final f in [..._strength, ..._flexBalance]) numeric(f),
      choice('strength_level', 'Level kekuatan'),
      choice('flexibility_level', 'Level kelenturan'),
      choice('balance_level', 'Level keseimbangan'),
      choice('cardio_fitness_level', 'Level kardio'),
    ])),
    ('Gaya hidup', Icons.spa_rounded, amber, rows([
      choice('activity_level', 'Aktivitas harian'),
      numeric(_lifestyleNum[0]),
      choice('sleep_quality', 'Kualitas tidur'),
      choice('stress_level', 'Tingkat stres'),
      choice('nutrition_quality', 'Kualitas nutrisi'),
      d['smokes'] == null ? null : ('Merokok', d['smokes'] == true || d['smokes'] == 1 ? 'Ya' : 'Tidak'),
      numeric(_lifestyleNum[1]),
      choice('motivation_level', 'Motivasi'),
      d['available_days_per_week'] == null ? null : ('Bisa berlatih', '${number(d['available_days_per_week'])} hari / minggu'),
      d['preferred_session_duration'] == null ? null : ('Durasi sesi', '${number(d['preferred_session_duration'])} menit'),
    ])),
    ('Riwayat kesehatan', Icons.medical_information_rounded, rose, rows([
      text('health_conditions', 'Kondisi kesehatan'),
      text('injuries_history', 'Riwayat cedera'),
      text('medications', 'Obat'),
      text('exercise_history', 'Riwayat olahraga'),
    ])),
    ('Target berikutnya', Icons.flag_rounded, cyan, rows([
      text('specific_goals', 'Target spesifik'),
      d['next_assessment_date'] == null ? null : ('Asesmen berikutnya', Fmt.date(d['next_assessment_date'], pattern: 'd MMM yyyy')),
      text('next_assessment_goals', 'Tujuan berikutnya'),
    ])),
  ];
  return groups.where((g) => g.$4.isNotEmpty).toList();
}

class _Step {
  const _Step(this.title, this.icon, this.color);
  final String title;
  final IconData icon;
  final Color color;
}

const _steps = [
  _Step('Dasar', Icons.straighten_rounded, brand),
  _Step('Komposisi & vital', Icons.monitor_heart_rounded, rose),
  _Step('Lingkar tubuh', Icons.accessibility_new_rounded, violet),
  _Step('Kebugaran', Icons.fitness_center_rounded, emerald),
  _Step('Gaya hidup', Icons.spa_rounded, amber),
  _Step('Tujuan & catatan', Icons.flag_rounded, cyan),
];

/// Bottom sheet to record an assessment / body measurement of a client, in six short steps.
/// Only height and weight are required; everything else is optional and saved with the same request.
/// Pops `true` once saved.
class RecordProgressSheet extends StatefulWidget {
  const RecordProgressSheet({super.key, required this.memberId, required this.name, this.initialType = 'progress', @visibleForTesting this.initialStep = 0, @visibleForTesting this.initialValues = const {}});
  final int memberId;
  final String name;
  final String initialType;

  /// For previews and tests: open on this step, with these field values already typed (keys as in the API, plus `height` / `weight`).
  final int initialStep;
  final Map<String, String> initialValues;

  @override
  State<RecordProgressSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<RecordProgressSheet> {
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final Map<String, TextEditingController> _num = {for (final f in _allNumeric) f.key: TextEditingController()};
  final Map<String, TextEditingController> _text = {for (final k in _texts) k: TextEditingController()};
  final Map<String, String> _choice = {};
  final Set<String> _goalSet = {};
  late String _type = _types.containsKey(widget.initialType) ? widget.initialType : 'progress';
  DateTime _date = DateTime.now();
  DateTime? _nextDate;
  bool _smokes = false;
  int? _days; // training days per week
  int? _session; // preferred session minutes
  int _step = 0;
  bool _busy = false;
  bool _dirty = false;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, _steps.length - 1);
    _height.text = widget.initialValues['height'] ?? '';
    _weight.text = widget.initialValues['weight'] ?? '';
    widget.initialValues.forEach((k, v) {
      (_num[k] ?? _text[k])?.text = v;
    });
    for (final c in [_height, _weight, ..._num.values, ..._text.values]) {
      c.addListener(() {
        if (!_dirty && mounted) _dirty = true;
      });
    }
    // The live read-outs (BMI, blood pressure, waist/hip) follow these.
    for (final c in [_height, _weight, _num['blood_pressure_systolic']!, _num['blood_pressure_diastolic']!, _num['waist_circumference']!, _num['hip_circumference']!]) {
      c.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_height, _weight, ..._num.values, ..._text.values]) {
      c.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------------ values

  double? _parse(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));
  double? get _h => _parse(_height);
  double? get _w => _parse(_weight);
  bool get _heightOk => _h != null && _h! >= 50 && _h! <= 300;
  bool get _weightOk => _w != null && _w! >= 20 && _w! <= 500;
  bool get _baseValid => _heightOk && _weightOk;
  double? get _bmi => _baseValid ? _w! / math.pow(_h! / 100, 2) : null;

  int get _filledOptional => _num.values.where((c) => c.text.trim().isNotEmpty).length + _text.values.where((c) => c.text.trim().isNotEmpty).length + _choice.length + _goalSet.length + (_days != null ? 1 : 0) + (_session != null ? 1 : 0);

  // ------------------------------------------------------------------ actions

  void _touch(VoidCallback f) => setState(() {
    _dirty = true;
    f();
  });

  void _go(int i) {
    if (i == _step) return;
    if (i > 0 && !_baseValid) {
      setState(() {
        _step = 0;
        _showErrors = true;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = i.clamp(0, _steps.length - 1));
  }

  Future<void> _pickDate({required bool next}) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: next ? (_nextDate ?? now.add(const Duration(days: 30))) : _date,
      firstDate: next ? now : DateTime(2020),
      lastDate: next ? now.add(const Duration(days: 365 * 2)) : now,
    );
    if (d == null) return;
    _touch(() => next ? _nextDate = d : _date = d);
  }

  Map<String, dynamic> _body() {
    final body = <String, dynamic>{
      'gym_member_id': widget.memberId,
      'assessment_type': _type,
      'assessment_date': Fmt.ymd(_date),
      'height': _h,
      'weight': _w,
    };
    for (final f in _allNumeric) {
      final v = _parse(_num[f.key]!);
      if (v != null) body[f.key] = f.integer ? v.round() : v;
    }
    _choice.forEach((k, v) => body[k] = v);
    for (final k in _texts) {
      final t = _text[k]!.text.trim();
      if (t.isNotEmpty) body[k] = t;
    }
    if (_goalSet.isNotEmpty) body['fitness_goals'] = _goals.keys.where(_goalSet.contains).toList();
    if (_days != null) body['available_days_per_week'] = _days;
    if (_session != null) body['preferred_session_duration'] = _session;
    body['smokes'] = _smokes;
    if (_nextDate != null) body['next_assessment_date'] = Fmt.ymd(_nextDate!);
    return body;
  }

  Future<void> _save() async {
    if (!_baseValid) {
      setState(() {
        _step = 0;
        _showErrors = true;
      });
      toast(context, 'Tinggi (50–300 cm) dan berat (20–500 kg) wajib diisi.', error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final ok = await runAction(context, () => Session.instance.api.post('/trainer/assessments', body: _body()), success: widget.initialType == 'initial' ? 'Asesmen tersimpan.' : 'Progres tersimpan.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) {
      _dirty = false;
      Navigator.pop(context, true);
    }
  }

  Future<void> _close() async {
    if (_dirty && !await confirm(context, 'Buang isian?', 'Data yang sudah diisi belum disimpan dan akan hilang.', action: 'Buang')) return;
    if (mounted) {
      _dirty = false;
      Navigator.pop(context);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final height = math.min(mq.size.height * .93, mq.size.height - mq.viewInsets.bottom - mq.padding.top - 8);
    final hint = Theme.of(context).hintColor;
    final last = _step == _steps.length - 1;
    final info = _steps[_step];

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: SizedBox(
          height: height,
          child: Column(children: [
            // header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 10),
              child: Row(children: [
                IconChip(info.icon, color: info.color, size: 46, filled: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.initialType == 'initial' ? 'Asesmen awal' : 'Catat progres', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                    Text('${widget.name} • ${_step + 1}/${_steps.length} ${info.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ]),
                ),
                if (!last && _baseValid) TextButton(onPressed: _busy ? null : _save, child: const Text('Simpan')),
                IconButton(tooltip: 'Tutup', onPressed: _close, icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            // progress
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _go(i),
                      child: Padding(
                        padding: EdgeInsets.only(right: i == _steps.length - 1 ? 0 : 5, top: 6, bottom: 6),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          height: 6,
                          decoration: BoxDecoration(
                            color: i < _step ? emerald : (i == _step ? _steps[i].color : hint.withValues(alpha: .22)),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            // body
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, alignment: Alignment.topCenter, children: [...previous, ?current]),
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _stepBody()),
                ),
              ),
            ),
            // footer
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
              decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .5)))),
              child: Row(children: [
                if (_step > 0) ...[
                  OutlinedButton.icon(onPressed: _busy ? null : () => _go(_step - 1), icon: const Icon(Icons.arrow_back_rounded, size: 18), label: const Text('Kembali'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52))),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : (last ? _save : () => _go(_step + 1)),
                    icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 20),
                    iconAlignment: last ? IconAlignment.start : IconAlignment.end,
                    label: Text(last ? 'Simpan asesmen' : 'Lanjut'),
                    style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _stepBody() => switch (_step) {
    0 => _basic(),
    1 => _compositionStep(),
    2 => _girthStep(),
    3 => _fitnessStep(),
    4 => _lifestyleStep(),
    _ => _goalsStep(),
  };

  // ------------------------------------------------------------------ step 1: basics

  List<Widget> _basic() {
    final bmi = _bmi;
    return [
      _Label('Jenis asesmen'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in _types.entries) _chip(e.value, _type == e.key, () => _touch(() => _type = e.key)),
      ]),
      const SizedBox(height: 14),
      _DateTile(label: 'Tanggal asesmen', value: Fmt.date(_date.toIso8601String(), pattern: 'EEEE, d MMM yyyy'), icon: Icons.event_rounded, onTap: () => _pickDate(next: false)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _BigField(controller: _height, label: 'Tinggi', unit: 'cm', icon: Icons.height_rounded, error: _showErrors && !_heightOk ? '50–300 cm' : null)),
        const SizedBox(width: 12),
        Expanded(child: _BigField(controller: _weight, label: 'Berat', unit: 'kg', icon: Icons.monitor_weight_rounded, error: _showErrors && !_weightOk ? '20–500 kg' : null)),
      ]),
      const SizedBox(height: 14),
      if (bmi != null) BmiScaleCard(bmi: bmi, heightCm: _h!) else _Hint('Isi tinggi dan berat untuk melihat BMI. Dua data ini wajib; sisanya opsional.'),
      const SizedBox(height: 18),
      _Label('Jenis kelamin'),
      _chips('gender'),
      const SizedBox(height: 14),
      _fields([_allNumeric.last]),
    ];
  }

  // ------------------------------------------------------------------ step 2: composition & vitals

  List<Widget> _compositionStep() {
    final s = _parse(_num['blood_pressure_systolic']!);
    final d = _parse(_num['blood_pressure_diastolic']!);
    final bp = (s != null && d != null) ? _bloodPressure(s, d) : null;
    return [
      _Section('Komposisi tubuh', Icons.pie_chart_rounded, amber),
      _fields(_composition),
      const SizedBox(height: 18),
      _Section('Tanda vital', Icons.favorite_rounded, rose),
      _fields(_vitals),
      if (bp != null) ...[
        const SizedBox(height: 12),
        _Readout(Icons.bloodtype_rounded, 'Tekanan darah ${s!.round()}/${d!.round()}', bp.$1, bp.$2),
      ],
    ];
  }

  (String, Color) _bloodPressure(double s, double d) {
    if (s < 90 || d < 60) return ('Rendah', cyan);
    if (s < 120 && d < 80) return ('Normal', emerald);
    if (s < 130 && d < 80) return ('Meningkat', amber);
    if (s < 140 && d < 90) return ('Hipertensi tahap 1', const Color(0xFFEA580C));
    return ('Hipertensi tahap 2', rose);
  }

  // ------------------------------------------------------------------ step 3: girth

  List<Widget> _girthStep() {
    final waist = _parse(_num['waist_circumference']!);
    final hip = _parse(_num['hip_circumference']!);
    final whr = (waist != null && hip != null && hip > 0) ? waist / hip : null;
    return [
      _Hint('Ukur dalam sentimeter. Isi yang diperlukan saja.'),
      const SizedBox(height: 12),
      _Section('Tubuh bagian atas', Icons.accessibility_new_rounded, violet),
      _fields(_girth.sublist(0, 6)),
      const SizedBox(height: 18),
      _Section('Tubuh bagian bawah', Icons.directions_walk_rounded, violet),
      _fields(_girth.sublist(6)),
      if (whr != null) ...[
        const SizedBox(height: 12),
        _Readout(Icons.donut_large_rounded, 'Rasio pinggang-pinggul ${whr.toStringAsFixed(2)}', whr < .9 ? 'Baik' : (whr < 1 ? 'Waspada' : 'Tinggi'), whr < .9 ? emerald : (whr < 1 ? amber : rose)),
      ],
    ];
  }

  // ------------------------------------------------------------------ step 4: fitness tests

  List<Widget> _fitnessStep() => [
    _Section('Kekuatan', Icons.fitness_center_rounded, emerald),
    _fields(_strength),
    const SizedBox(height: 10),
    _Label('Level kekuatan'),
    _chips('strength_level'),
    const SizedBox(height: 18),
    _Section('Kelenturan & keseimbangan', Icons.self_improvement_rounded, emerald),
    _fields(_flexBalance),
    const SizedBox(height: 10),
    _Label('Level kelenturan'),
    _chips('flexibility_level'),
    const SizedBox(height: 10),
    _Label('Level keseimbangan'),
    _chips('balance_level'),
    const SizedBox(height: 18),
    _Section('Kardio', Icons.directions_run_rounded, emerald),
    _Label('Level kebugaran kardio'),
    _chips('cardio_fitness_level'),
  ];

  // ------------------------------------------------------------------ step 5: lifestyle & health

  List<Widget> _lifestyleStep() => [
    _Section('Aktivitas & pola hidup', Icons.spa_rounded, amber),
    _Label('Tingkat aktivitas harian'),
    _chips('activity_level'),
    const SizedBox(height: 12),
    _fields(_lifestyleNum),
    const SizedBox(height: 10),
    _Label('Kualitas tidur'),
    _chips('sleep_quality'),
    const SizedBox(height: 10),
    _Label('Tingkat stres'),
    _chips('stress_level'),
    const SizedBox(height: 10),
    _Label('Kualitas nutrisi'),
    _chips('nutrition_quality'),
    const SizedBox(height: 8),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Merokok', style: TextStyle(fontWeight: FontWeight.w800)),
      value: _smokes,
      onChanged: (v) => _touch(() => _smokes = v),
    ),
    const SizedBox(height: 10),
    _Section('Latihan', Icons.event_repeat_rounded, brand),
    _Label('Motivasi'),
    _chips('motivation_level'),
    const SizedBox(height: 10),
    _Label('Bisa berlatih (hari / minggu)'),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (var d = 1; d <= 7; d++) _chip('$d', _days == d, () => _touch(() => _days = _days == d ? null : d)),
    ]),
    const SizedBox(height: 10),
    _Label('Durasi sesi yang diinginkan'),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final m in const [30, 45, 60, 90, 120]) _chip('$m mnt', _session == m, () => _touch(() => _session = _session == m ? null : m)),
    ]),
    const SizedBox(height: 18),
    _Section('Riwayat kesehatan', Icons.medical_information_rounded, rose),
    _textField('health_conditions', 'Kondisi kesehatan', 'Mis. asma, hipertensi, diabetes'),
    _textField('injuries_history', 'Riwayat cedera', 'Mis. cedera lutut kiri 2023'),
    _textField('medications', 'Obat yang dikonsumsi', ''),
    _textField('exercise_history', 'Riwayat olahraga', 'Mis. rutin lari 2x/minggu'),
  ];

  // ------------------------------------------------------------------ step 6: goals, notes, review

  List<Widget> _goalsStep() {
    final bmi = _bmi;
    return [
      _Section('Tujuan klien', Icons.flag_rounded, cyan),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in _goals.entries) _filter(e.value, _goalSet.contains(e.key), (on) => _touch(() => on ? _goalSet.add(e.key) : _goalSet.remove(e.key))),
      ]),
      const SizedBox(height: 12),
      _textField('specific_goals', 'Target spesifik', 'Mis. turun 5 kg dalam 3 bulan'),
      const SizedBox(height: 6),
      _Section('Catatan trainer', Icons.edit_note_rounded, violet),
      _textField('trainer_notes', 'Catatan trainer', 'Hanya untuk trainer'),
      _textField('recommendations', 'Rekomendasi untuk klien', 'Klien melihat ini di aplikasinya'),
      _DateTile(
        label: 'Asesmen berikutnya',
        value: _nextDate == null ? 'Belum dijadwalkan' : Fmt.date(_nextDate!.toIso8601String(), pattern: 'EEEE, d MMM yyyy'),
        icon: Icons.event_available_rounded,
        onTap: () => _pickDate(next: true),
        onClear: _nextDate == null ? null : () => _touch(() => _nextDate = null),
      ),
      const SizedBox(height: 18),
      Panel(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [IconChip(Icons.fact_check_rounded, color: emerald, size: 36), SizedBox(width: 10), Text('Ringkasan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15))]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Pill('${_types[_type]}', brand),
            if (_baseValid) _Pill('${_h!.toStringAsFixed(_h! % 1 == 0 ? 0 : 1)} cm • ${_w!.toStringAsFixed(_w! % 1 == 0 ? 0 : 1)} kg', violet),
            if (bmi != null) _Pill('BMI ${bmi.toStringAsFixed(1)} • ${bmiCategory(bmi).$1}', bmiCategory(bmi).$2),
            _Pill('$_filledOptional data tambahan', _filledOptional > 0 ? emerald : Theme.of(context).hintColor),
          ]),
          if (!_baseValid) ...[
            const SizedBox(height: 10),
            const Text('Tinggi dan berat belum diisi (langkah 1).', style: TextStyle(color: rose, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ],
        ]),
      ),
    ];
  }

  // ------------------------------------------------------------------ building blocks

  Widget _chips(String key) => Wrap(spacing: 8, runSpacing: 8, children: [
    for (final e in _choices[key]!.entries) _chip(e.value, _choice[key] == e.key, () => _touch(() => _choice[key] == e.key ? _choice.remove(key) : _choice[key] = e.key)),
  ]);

  /// Single-choice chip: tinted when off, solid brand when on (the sheet is white, so the app's white chips would vanish).
  Widget _chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: on,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    backgroundColor: brand.withValues(alpha: .07),
    selectedColor: brand,
    labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Colors.white : null),
  );

  Widget _filter(String label, bool on, ValueChanged<bool> onChanged) => FilterChip(
    label: Text(label),
    selected: on,
    showCheckmark: false,
    onSelected: onChanged,
    backgroundColor: brand.withValues(alpha: .07),
    selectedColor: brand,
    labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Colors.white : null),
  );

  Widget _textField(String key, String label, String hint) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: _text[key],
      minLines: 1,
      maxLines: 3,
      maxLength: 2000,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: label, hintText: hint.isEmpty ? null : hint, isDense: true, counterText: '', filled: true, fillColor: brand.withValues(alpha: .05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
    ),
  );

  /// Two-column grid of numeric fields.
  Widget _fields(List<_Num> items) => LayoutBuilder(builder: (context, c) {
    final w = (c.maxWidth - 10) / 2;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final f in items)
        SizedBox(
          width: w,
          child: TextField(
            controller: _num[f.key],
            keyboardType: TextInputType.numberWithOptions(decimal: !f.integer, signed: f.signed),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(f.integer ? r'[0-9]' : (f.signed ? r'[0-9.,\-]' : r'[0-9.,]')))],
            decoration: InputDecoration(
              labelText: f.label,
              suffixText: f.unit,
              isDense: true,
              filled: true,
              fillColor: brand.withValues(alpha: .05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
    ]);
  });
}

/// Indonesian BMI category and its colour.
(String, Color) bmiCategory(double bmi) => bmi < 18.5 ? ('Kurus', cyan) : bmi < 25 ? ('Normal', emerald) : bmi < 30 ? ('Berat berlebih', amber) : ('Obesitas', rose);

// ---------------------------------------------------------------------------------------------- widgets

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.icon, this.color);
  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(children: [
      Container(height: 30, width: 30, decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 17, color: color)),
      const SizedBox(width: 10),
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, letterSpacing: -.2))),
    ]),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: brand.withValues(alpha: .06), borderRadius: BorderRadius.circular(14)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded, size: 18, color: brand),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5, height: 1.35))),
    ]),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
  );
}

class _Readout extends StatelessWidget {
  const _Readout(this.icon, this.text, this.verdict, this.color);
  final IconData icon;
  final String text;
  final String verdict;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
      const SizedBox(width: 8),
      _Pill(verdict, color),
    ]),
  );
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.label, required this.value, required this.icon, required this.onTap, this.onClear});
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Material(
    color: brand.withValues(alpha: .05),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(children: [
          Icon(icon, color: brand, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Theme.of(context).hintColor)),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            ]),
          ),
          if (onClear != null) IconButton(onPressed: onClear, tooltip: 'Hapus tanggal', icon: const Icon(Icons.close_rounded, size: 18), visualDensity: VisualDensity.compact) else const Icon(Icons.chevron_right_rounded),
        ]),
      ),
    ),
  );
}

/// Large numeric input for height and weight.
class _BigField extends StatelessWidget {
  const _BigField({required this.controller, required this.label, required this.unit, required this.icon, this.error});
  final TextEditingController controller;
  final String label;
  final String unit;
  final IconData icon;
  final String? error;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
    decoration: BoxDecoration(
      color: brand.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: error != null ? rose : Colors.transparent, width: 1.5),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 16, color: brand),
        const SizedBox(width: 6),
        Text('$label *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
      ]),
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.5),
        decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: '0', suffixText: unit, suffixStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor), contentPadding: const EdgeInsets.symmetric(vertical: 6), filled: false),
      ),
      if (error != null) Text(error!, style: const TextStyle(color: rose, fontSize: 11.5, fontWeight: FontWeight.w800)),
    ]),
  );
}

/// BMI with a coloured scale (15–35) and the weight range that would be "normal" for this height.
/// Shared by the trainer's assessment sheet and the member's result page.
class BmiScaleCard extends StatelessWidget {
  const BmiScaleCard({super.key, required this.bmi, required this.heightCm});
  final double bmi;
  final double heightCm;

  @override
  Widget build(BuildContext context) {
    final cat = bmiCategory(bmi);
    final m2 = math.pow(heightCm / 100, 2).toDouble();
    final pos = ((bmi - 15) / 20).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cat.$2.withValues(alpha: .09), borderRadius: BorderRadius.circular(18), border: Border.all(color: cat.$2.withValues(alpha: .35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(bmi.toStringAsFixed(1), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1, color: cat.$2, letterSpacing: -.8)),
          const SizedBox(width: 6),
          Text('BMI', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
          const SizedBox(width: 8),
          Expanded(child: Align(alignment: Alignment.centerRight, child: _Pill(cat.$1, cat.$2))),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 18,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                right: 0,
                top: 5,
                child: Row(children: [
                  for (final seg in const [(35, cyan), (65, emerald), (50, amber), (50, rose)])
                    Expanded(flex: seg.$1, child: Container(height: 8, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: seg.$2, borderRadius: BorderRadius.circular(99)))),
                ]),
              ),
              Positioned(left: (w * pos - 9).clamp(0.0, w - 18).toDouble(), top: 0, child: Container(height: 18, width: 18, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: cat.$2, width: 4)))),
            ]),
          );
        }),
        const SizedBox(height: 10),
        Text('Berat ideal untuk tinggi ini: ${(18.5 * m2).toStringAsFixed(1)}–${(24.9 * m2).toStringAsFixed(1)} kg', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
