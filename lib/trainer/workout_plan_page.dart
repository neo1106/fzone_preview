import 'workout_template_sheet.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'progress_page.dart';

/// A workout plan is built from an assessment: a client without one cannot get a plan yet.
/// Explains that, offers to record the initial assessment right away and returns true once it is saved.
Future<bool> _assessFirst(BuildContext context, {required int memberId, required String name}) async {
  final go = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _AssessmentRequiredSheet(name: name));
  if (go != true || !context.mounted) return false;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => RecordProgressSheet(memberId: memberId, name: name, initialType: 'initial'),
  );
  return saved == true;
}

class _AssessmentRequiredSheet extends StatelessWidget {
  const _AssessmentRequiredSheet({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: IconChip(Icons.assignment_late_rounded, color: amber, size: 60, filled: true)),
          const SizedBox(height: 14),
          const Text('Asesmen dulu', textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: -.3)),
          const SizedBox(height: 6),
          Text('Workout plan disusun dari kondisi awal klien. Catat asesmen fitness $name lebih dulu, baru plan bisa dibuat.', textAlign: TextAlign.center, style: TextStyle(color: hint, fontSize: 13.5, height: 1.4)),
          const SizedBox(height: 18),
          const _Steps(current: 0),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.assignment_add),
            label: const Text('Buat asesmen sekarang'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
          ),
          const SizedBox(height: 4),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Nanti saja')),
        ]),
      ),
    );
  }
}

/// Asesmen → Buat plan → Isi latihan.
class _Steps extends StatelessWidget {
  const _Steps({required this.current});
  final int current;

  static const _labels = ['Asesmen', 'Buat plan', 'Isi latihan'];

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    Widget dot(int i) {
      final done = i < current;
      final on = i == current;
      return SizedBox(width: 84, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 30,
          width: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: done ? emerald : (on ? brand : hint.withValues(alpha: .15)), shape: BoxShape.circle),
          child: done ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: on ? Colors.white : hint)),
        ),
        const SizedBox(height: 5),
        FittedBox(fit: BoxFit.scaleDown, child: Text(_labels[i], maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: on ? FontWeight.w900 : FontWeight.w700, color: on || done ? null : hint))),
      ]));
    }

    Widget line(int i) => Expanded(child: Container(height: 2, margin: const EdgeInsets.only(bottom: 20), color: i < current ? emerald : hint.withValues(alpha: .2)));
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [dot(0), line(0), dot(1), line(1), dot(2)]);
  }
}

/// Trainer: workout plans of clients on a "Berbasis Workout" PT package.
/// 1 meeting = 1 session = 1 plan day; the plan's days repeat every week of the package.
class WorkoutPlanPage extends StatefulWidget {
  const WorkoutPlanPage({super.key});

  @override
  State<WorkoutPlanPage> createState() => _WorkoutPlanPageState();
}

class _WorkoutPlanPageState extends State<WorkoutPlanPage> {
  String _filter = '';
  int _version = 0;

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/trainer/workout-plans');
    return asList(res['data']).map(asMap).toList();
  }

  Future<void> _open(Map<String, dynamic> r) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => WorkoutPlanEditorPage(subscriptionId: toNum(r['subscription_id']).toInt(), memberName: pick(asMap(r['member']), ['name'], 'Klien'))),
    );
    if (changed == true && mounted) setState(() => _version++);
  }

  /// FAB: pick a workout client without a plan, create the plan right away and open the editor.
  Future<void> _create() async {
    final all = await runAction(context, _load);
    if (all == null || !mounted) return;
    final pending = all.where((r) => r['plan'] == null).toList();
    if (pending.isEmpty) {
      toast(context, all.isEmpty ? 'Belum ada klien dengan paket Berbasis Workout.' : 'Semua klien sudah punya plan.');
      return;
    }
    final picked = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _NoPlanPicker(pending));
    if (picked == null || !mounted) return;
    if (picked['has_assessment'] == false) {
      // No plan without an assessment: record it first, then carry on with the plan.
      final m = asMap(picked['member']);
      final done = await _assessFirst(context, memberId: toNum(m['id']).toInt(), name: pick(m, ['name'], 'klien'));
      if (!mounted) return;
      if (!done) {
        setState(() => _version++);
        return;
      }
    }
    final id = toNum(picked['subscription_id']).toInt();
    final res = await runAction(context, () => Session.instance.api.post('/trainer/workout-plans/$id/plan'), success: 'Plan dibuat. Isi latihan tiap hari lalu simpan.');
    if (res == null || !mounted) return;
    setState(() => _version++);
    await _open(picked);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Workout Plan',
    body: Stack(children: [
      Positioned.fill(child: _content()),
      Positioned(
        right: 16,
        bottom: 104,
        child: FloatingActionButton(onPressed: _create, tooltip: 'Buat workout plan', shape: const CircleBorder(), backgroundColor: brand, foregroundColor: Colors.white, child: const Icon(Icons.add_rounded)),
      ),
    ]),
  );

  Widget _content() => AsyncBody<List<Map<String, dynamic>>>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, all, reload) {
        final withPlan = all.where((r) => r['plan'] != null).length;
        final needAssessment = all.where((r) => r['plan'] == null && r['has_assessment'] == false).length;
        final items = switch (_filter) {
          'none' => all.where((r) => r['plan'] == null).toList(),
          'done' => all.where((r) => r['plan'] != null).toList(),
          _ => all,
        };
        return pageList(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), [
          _PlanHero(total: all.length, withPlan: withPlan),
          if (needAssessment > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(18), border: Border.all(color: amber.withValues(alpha: .4))),
              child: Row(children: [
                const Icon(Icons.assignment_late_rounded, color: amber),
                const SizedBox(width: 10),
                Expanded(child: Text('$needAssessment klien perlu asesmen sebelum dibuatkan plan', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in const {'': 'Semua', 'none': 'Belum ada plan', 'done': 'Sudah ada plan'}.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(f.value), selected: _filter == f.key, onSelected: (_) => setState(() => _filter = f.key)),
                ),
            ]),
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            EmptyBox(all.isEmpty ? 'Belum ada klien dengan paket Berbasis Workout.' : 'Tidak ada klien di filter ini.', icon: Icons.assignment_outlined)
          else
            for (final r in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PlanTile(r, onTap: () => _open(r))),
        ]);
      },
    );
}

/// Sheet listing workout clients that do not have a plan yet.
class _NoPlanPicker extends StatelessWidget {
  const _NoPlanPicker(this.items);
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const IconChip(Icons.assignment_rounded, filled: true, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Buat workout plan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text(
                    items.any((r) => r['has_assessment'] == false) ? '${items.length} klien belum punya plan • ${items.where((r) => r['has_assessment'] == false).length} perlu asesmen' : '${items.length} klien belum punya plan',
                    style: TextStyle(color: hint, fontSize: 12.5),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final r = items[i];
                  final m = asMap(r['member']);
                  return Material(
                    color: brand.withValues(alpha: .04),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.pop(context, r),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: brand.withValues(alpha: .10))),
                        child: Row(children: [
                          Avatar(name: pick(m, ['name'], '?'), photo: m['avatar'], size: 42),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(pick(m, ['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                              Text('${pick(r, ['package'], '-')} • ${toNum(r['days_per_week']).toInt()} hari/minggu', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12)),
                            ]),
                          ),
                          if (r['has_assessment'] == false)
                            const _Tag('Perlu asesmen', amber)
                          else
                            Icon(Icons.add_circle_outline_rounded, color: hint),
                        ]),
                      ),
                    ),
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

class _PlanHero extends StatelessWidget {
  const _PlanHero({required this.total, required this.withPlan});
  final int total;
  final int withPlan;

  @override
  Widget build(BuildContext context) {
    final rate = total == 0 ? 0.0 : withPlan / total;
    return HeroCard(
      colors: const [Color(0xFF111827), Color(0xFF4338CA), Color(0xFF7C3AED)],
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const GlassPill('Berbasis Workout', icon: Icons.assignment_rounded),
            const SizedBox(height: 12),
            Text('$total', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
            const SizedBox(height: 4),
            const Text('Klien workout aktif', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 10),
            Text(total - withPlan > 0 ? '${total - withPlan} klien belum punya plan' : (total == 0 ? 'Belum ada klien' : 'Semua klien sudah punya plan'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ]),
        ),
        Ring(
          value: rate,
          size: 92,
          stroke: 9,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(rate * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1)),
            const Text('ada plan', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(this.r, {required this.onTap});
  final Map<String, dynamic> r;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final member = asMap(r['member']);
    final plan = r['plan'] == null ? null : asMap(r['plan']);
    final perWeek = toNum(r['days_per_week']).toInt();
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Avatar(name: pick(member, ['name'], '?'), photo: member['avatar'], size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pick(member, ['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('${pick(r, ['package'], '-')} • sisa ${toNum(r['remaining_sessions']).toInt()} sesi', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (plan == null && r['has_assessment'] == false)
                const _Tag('Perlu asesmen', rose)
              else
                _Tag(plan == null ? 'Belum ada plan' : '${toNum(plan['days']).toInt()} hari • ${toNum(plan['exercises']).toInt()} latihan', plan == null ? amber : emerald),
              _Tag('$perWeek pertemuan/minggu', violet),
            ]),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: hint),
      ]),
    );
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

// ---------------------------------------------------------------------------------------------- editor

class _Ex {
  _Ex({required this.exerciseId, required this.name, int sets = 3, String reps = '10', int rest = 60, String notes = ''})
    : sets = TextEditingController(text: '$sets'),
      reps = TextEditingController(text: reps),
      rest = TextEditingController(text: '$rest'),
      notes = TextEditingController(text: notes),
      showNotes = notes.isNotEmpty;
  String exerciseId;
  String name;
  final TextEditingController sets, reps, rest, notes;
  bool showNotes;

  int get setCount => int.tryParse(sets.text.trim()) ?? 0;
  int get restSeconds => int.tryParse(rest.text.trim()) ?? 0;

  void dispose() {
    sets.dispose();
    reps.dispose();
    rest.dispose();
    notes.dispose();
  }

  Map<String, dynamic> toJson() => {
    'exercise_id': exerciseId,
    'sets': int.tryParse(sets.text.trim()) ?? 0,
    'reps': reps.text.trim(),
    'rest': int.tryParse(rest.text.trim()) ?? 0,
    'notes': notes.text.trim(),
  };
}

class _Day {
  _Day({required this.id, this.inUse = false, String name = '', String notes = '', List<_Ex>? exercises})
    : name = TextEditingController(text: name),
      notes = TextEditingController(text: notes),
      exercises = exercises ?? [];
  final int id; // 0 = a day added in the editor, not saved yet
  final bool inUse; // a session already follows this day: it cannot be removed
  final TextEditingController name, notes;
  final List<_Ex> exercises;

  int get totalSets => exercises.fold(0, (n, e) => n + e.setCount);

  /// Rough session length: ~40 s of work per set plus the rest between sets.
  int get estimatedMinutes => (exercises.fold<int>(0, (n, e) => n + e.setCount * (40 + e.restSeconds)) / 60).round();

  void dispose() {
    name.dispose();
    notes.dispose();
    for (final e in exercises) {
      e.dispose();
    }
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name.text.trim(), 'notes': notes.text.trim(), 'exercises': [for (final e in exercises) e.toJson()]};
}

/// Create / edit the workout plan of one subscription.
class WorkoutPlanEditorPage extends StatefulWidget {
  const WorkoutPlanEditorPage({super.key, required this.subscriptionId, required this.memberName});
  final int subscriptionId;
  final String memberName;

  @override
  State<WorkoutPlanEditorPage> createState() => _WorkoutPlanEditorPageState();
}

class _WorkoutPlanEditorPageState extends State<WorkoutPlanEditorPage> {
  static const _dayColors = [violet, brand, emerald, amber, rose, cyan, Color(0xFFDB2777)];

  Map<String, dynamic> _info = {};
  List<Map<String, dynamic>> _catalog = [];
  final List<_Day> _days = [];
  bool _loading = true;
  bool _busy = false;
  bool _changed = false; // something was saved: the list behind this page must refresh
  bool _dirty = false; // edits not saved yet
  int _selected = 0;
  Object? _error;

  String get _path => '/trainer/workout-plans/${widget.subscriptionId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final d in _days) {
      d.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty) setState(() => _dirty = true);
  }

  /// How many days the plan may have (the server sends the limit; one different workout per meeting at most).
  int get _maxDays => toNum(_info['max_days']).toInt() > 0 ? toNum(_info['max_days']).toInt() : 7;
  bool get _canAddDay => _days.length < _maxDays;

  void _addDay() {
    if (!_canAddDay) return;
    setState(() {
      _days.add(_Day(id: 0, name: 'Hari ${_days.length + 1}'));
      _selected = _days.length - 1;
      _dirty = true;
    });
  }

  Future<void> _removeDay(int index) async {
    final day = _days[index];
    if (_days.length <= 1 || day.inUse) return;
    final title = day.name.text.trim().isEmpty ? 'Hari ${index + 1}' : day.name.text.trim();
    final ok = await confirm(context, 'Hapus hari', 'Hapus "$title" beserta ${day.exercises.length} latihannya dari plan? Perubahan tersimpan saat Anda menyimpan plan.', action: 'Hapus');
    if (!ok || !mounted) return;
    setState(() {
      _days.removeAt(index).dispose();
      if (_selected >= _days.length) _selected = _days.length - 1;
      _dirty = true;
    });
  }

  void _apply(Map<String, dynamic> data) {
    for (final d in _days) {
      d.dispose();
    }
    _days.clear();
    _info = data;
    for (final d in asList(data['days']).map(asMap)) {
      _days.add(_Day(
        id: toNum(d['id']).toInt(),
        inUse: d['in_use'] == true,
        name: str(d['name']),
        notes: str(d['notes']),
        exercises: [
          for (final e in asList(d['exercises']).map(asMap))
            _Ex(exerciseId: str(e['exercise_id']), name: pick(e, ['name'], 'Latihan'), sets: toNum(e['sets']).toInt(), reps: str(e['reps'], '10'), rest: toNum(e['rest']).toInt(), notes: str(e['notes'])),
        ],
      ));
    }
    if (_selected >= _days.length) _selected = _days.isEmpty ? 0 : _days.length - 1;
    _dirty = false;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = Session.instance.api;
      final r = await Future.wait([api.get(_path), if (_catalog.isEmpty) api.get('/trainer/workout-plans/exercises')]);
      if (!mounted) return;
      setState(() {
        _apply(asMap(r[0]['data']));
        if (r.length > 1) _catalog = asList(r[1]['data']).map(asMap).toList();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  /// Gate for a client without an assessment: record it, then reload so the "create plan" step unlocks.
  Future<void> _assess() async {
    final m = asMap(_info['member']);
    final name = pick(m, ['name'], widget.memberName);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RecordProgressSheet(memberId: toNum(m['id']).toInt(), name: name, initialType: 'initial'),
    );
    if (saved == true && mounted) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _createPlan() async {
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.post('$_path/plan'), success: 'Plan dibuat. Isi latihan tiap hari lalu simpan.');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) {
        _apply(asMap(res['data']));
        _changed = true;
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.put('$_path/plan', body: {'days': [for (final d in _days) d.toJson()]}), success: 'Plan disimpan.');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) {
        _changed = true;
        _dirty = false;
      }
    });
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Hapus plan', 'Hapus seluruh plan ini? Langganan kembali berjalan sebagai Berbasis Sesi.', action: 'Hapus')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.delete('$_path/plan'), success: 'Plan dihapus.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res != null) {
      _dirty = false;
      Navigator.pop(context, true);
    }
  }

  /// Opens the template sheet: apply one to the days below, or save the current plan as a new template.
  Future<void> _openTemplates() async {
    final hasContent = _days.any((d) => d.exercises.isNotEmpty);
    final choice = await showModalBottomSheet<TemplateChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => WorkoutTemplateSheet(canSave: hasContent),
    );
    if (choice == null || !mounted) return;
    if (choice.save) {
      await _saveAsTemplate();
    } else if (choice.id != null) {
      await _applyTemplate(choice.id!);
    }
  }

  /// Fills the plan's days with the template. Nothing is saved until the trainer presses Simpan; existing days keep
  /// their ids (a day that sessions already follow must not be recreated), extra template days are added up to the limit.
  Future<void> _applyTemplate(int id) async {
    if (_days.any((d) => d.exercises.isNotEmpty) && !await confirm(context, 'Terapkan template', 'Hari-hari yang sudah terisi akan diganti isinya dengan template. Perubahan baru tersimpan setelah Anda menekan Simpan.', action: 'Terapkan')) {
      return;
    }
    if (!mounted) return;
    final res = await runAction(context, () => Session.instance.api.get('/trainer/workout-templates/$id'));
    if (res == null || !mounted) return;
    final t = asMap(res['data']);
    final tDays = asList(t['days']).map(asMap).toList();
    var applied = 0, cut = 0;
    setState(() {
      for (var i = 0; i < tDays.length; i++) {
        final td = tDays[i];
        _Day day;
        if (i < _days.length) {
          day = _days[i];
        } else if (_canAddDay) {
          day = _Day(id: 0);
          _days.add(day);
        } else {
          cut++;
          continue;
        }
        day.name.text = str(td['name']);
        day.notes.text = str(td['notes']);
        for (final e in day.exercises) {
          e.dispose();
        }
        day.exercises
          ..clear()
          ..addAll([
            for (final e in asList(td['exercises']).map(asMap))
              _Ex(exerciseId: str(e['exercise_id']), name: pick(e, ['name'], 'Latihan'), sets: toNum(e['sets']).toInt(), reps: str(e['reps'], '10'), rest: toNum(e['rest']).toInt(), notes: str(e['notes'])),
          ]);
        applied++;
      }
      _selected = 0;
      _dirty = true;
    });
    final skipped = toNum(t['skipped']).toInt();
    final notes = [
      if (cut > 0) '$cut hari template dilewati (batas $_maxDays hari)',
      if (skipped > 0) '$skipped latihan dilewati karena sudah tidak tersedia',
    ];
    toast(context, 'Template "${str(t['name'])}" diterapkan ke $applied hari.${notes.isEmpty ? '' : ' ${notes.join('; ')}.'} Periksa lalu tekan Simpan.');
  }

  Future<void> _saveAsTemplate() async {
    final days = [for (final d in _days) if (d.exercises.isNotEmpty) d];
    if (days.isEmpty) return;
    final name = TextEditingController(text: 'Template ${_days.length} hari');
    final desc = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan sebagai template'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: name, maxLength: 100, autofocus: true, decoration: const InputDecoration(labelText: 'Nama template')),
          TextField(controller: desc, maxLength: 500, maxLines: 2, decoration: const InputDecoration(labelText: 'Deskripsi (opsional)')),
          const SizedBox(height: 4),
          Text('${days.length} hari yang sudah berisi latihan akan disimpan. Template bisa dipakai trainer lain di gym ini.', style: TextStyle(fontSize: 12, color: Theme.of(ctx).hintColor)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    final title = name.text.trim();
    final description = desc.text.trim();
    name.dispose();
    desc.dispose();
    if (ok != true || !mounted) return;
    if (title.isEmpty) {
      toast(context, 'Nama template wajib diisi.', error: true);
      return;
    }
    await runAction(
      context,
      () => Session.instance.api.post('/trainer/workout-templates', body: {
        'name': title,
        'description': description,
        'days': [
          for (final d in days) {'name': d.name.text.trim().isEmpty ? 'Hari' : d.name.text.trim(), 'notes': d.notes.text.trim(), 'exercises': [for (final e in d.exercises) e.toJson()]},
        ],
      }),
      success: 'Template "$title" disimpan.',
    );
  }

  Future<void> _pickExercise(_Day day, {_Ex? replace}) async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ExercisePicker(groups: _catalog, replacing: replace?.name),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dirty = true;
      if (replace != null) {
        replace
          ..exerciseId = str(picked['id'])
          ..name = str(picked['name'])
          ..sets.text = '${toNum(picked['sets']).toInt()}'
          ..reps.text = str(picked['reps'], '10');
      } else {
        day.exercises.add(_Ex(exerciseId: str(picked['id']), name: str(picked['name']), sets: toNum(picked['sets']).toInt(), reps: str(picked['reps'], '10')));
      }
    });
  }

  void _reorder(_Day day, int from, int to) {
    setState(() {
      day.exercises.insert(to, day.exercises.removeAt(from));
      _dirty = true;
    });
  }

  void _removeExercise(_Day day, int i) {
    setState(() {
      day.exercises.removeAt(i).dispose();
      _dirty = true;
    });
  }

  Future<void> _leave() async {
    if (_dirty && !await confirm(context, 'Perubahan belum disimpan', 'Keluar tanpa menyimpan? Perubahan di plan ini akan hilang.', action: 'Keluar')) return;
    if (mounted) Navigator.pop(context, _changed);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: SubPage(
      title: 'Workout Plan',
      actions: [
        if (!_loading && _error == null && _info['has_plan'] == true)
          PopupMenuButton<String>(
            tooltip: 'Menu plan',
            onSelected: (v) {
              if (v == 'delete' && !_busy) _delete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline_rounded, color: rose, size: 20), SizedBox(width: 10), Text('Hapus plan', style: TextStyle(color: rose, fontWeight: FontWeight.w700))])),
            ],
          ),
      ],
      body: _body(),
    ),
  );

  // ------------------------------------------------------------------ states

  Widget _hero({required bool withStats}) {
    final member = asMap(_info['member']);
    final name = pick(member, ['name'], widget.memberName);
    final perWeek = toNum(_info['days_per_week']).toInt();
    final exercises = _days.fold<int>(0, (n, d) => n + d.exercises.length);
    final sets = _days.fold<int>(0, (n, d) => n + d.totalSets);
    return HeroCard(
      colors: const [Color(0xFF111827), Color(0xFF4338CA), Color(0xFF7C3AED)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Avatar(name: name, photo: member['avatar'], size: 50),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.3)),
              const SizedBox(height: 2),
              Text(pick(_info, ['package'], 'Paket workout'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GlassPill('$perWeek pertemuan/minggu', icon: Icons.event_repeat_rounded),
          GlassPill('${toNum(_info['total_sessions']).toInt()} sesi • ±${toNum(_info['weeks']).toInt()} minggu', icon: Icons.calendar_month_rounded),
          if (_info['assessment'] != null) GlassPill('Asesmen ${Fmt.date(asMap(_info['assessment'])['date'], pattern: 'd MMM yyyy')}', icon: Icons.verified_rounded),
        ]),
        if (withStats) ...[
          const SizedBox(height: 14),
          Row(children: [
            _HeroStat('${_days.length}', 'hari latihan'),
            _HeroStat('$exercises', 'latihan'),
            _HeroStat('$sets', 'total set'),
          ]),
        ],
      ]),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Padding(padding: const EdgeInsets.all(20), child: ErrorBox('$_error', onRetry: _load)));
    final hint = Theme.of(context).hintColor;
    final hasPlan = _info['has_plan'] == true;
    final perWeek = toNum(_info['days_per_week']).toInt();

    if (_info['is_workout'] != true) {
      return NarrowPage(
        maxWidth: 760,
        child: pageList([
          _hero(withStats: false),
          const SizedBox(height: 16),
          const Panel(child: EmptyBox('Paket ini Berbasis Sesi. Workout plan hanya untuk paket Berbasis Workout.', icon: Icons.event_available_outlined)),
        ]),
      );
    }

    if (!hasPlan) {
      final needsAssessment = _info['has_assessment'] == false;
      final name = pick(asMap(_info['member']), ['name'], widget.memberName);
      return NarrowPage(
        maxWidth: 760,
        child: pageList([
          _hero(withStats: false),
          const SizedBox(height: 16),
          Panel(
            padding: const EdgeInsets.all(22),
            child: Column(children: [
              IconChip(needsAssessment ? Icons.assignment_late_rounded : Icons.assignment_rounded, color: needsAssessment ? amber : violet, size: 64, filled: true),
              const SizedBox(height: 16),
              Text(needsAssessment ? 'Asesmen fitness diperlukan' : 'Belum ada workout plan', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, letterSpacing: -.3)),
              const SizedBox(height: 6),
              Text(
                needsAssessment
                    ? 'Workout plan disusun dari kondisi awal klien. Catat asesmen untuk $name lebih dulu, lalu plan bisa dibuat.'
                    : 'Susun program latihan per pertemuan. Plan akan diulang tiap minggu selama paket berjalan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: hint, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 20),
              _Steps(current: needsAssessment ? 0 : 1),
              const SizedBox(height: 20),
              if (!needsAssessment)
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                  for (var i = 0; i < perWeek; i++) _Tag('Hari ${i + 1}', _dayColors[i % _dayColors.length]),
                ]),
              if (!needsAssessment) const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: needsAssessment
                    ? FilledButton.icon(
                        onPressed: _busy ? null : _assess,
                        icon: const Icon(Icons.assignment_add),
                        label: const Text('Buat asesmen sekarang'),
                        style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
                      )
                    : FilledButton.icon(
                        onPressed: _busy ? null : _createPlan,
                        icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.add_rounded),
                        label: Text('Buat plan ($perWeek hari)'),
                        style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
                      ),
              ),
              if (needsAssessment) ...[
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: hint),
                  const SizedBox(width: 5),
                  Flexible(child: Text('Buat plan terkunci sampai asesmen tersimpan', textAlign: TextAlign.center, style: TextStyle(color: hint, fontSize: 12))),
                ]),
              ],
            ]),
          ),
        ]),
      );
    }

    // Leave room for the floating bottom navigation on phones; nothing to clear with a side menu.
    final barBottom = AppNav.available && !AppNav.useSidebar(context) ? 98.0 : 16.0;
    final day = _days.isEmpty ? null : _days[_selected];
    final bg = Theme.of(context).scaffoldBackgroundColor;

    return Stack(children: [
      Positioned.fill(
        child: NarrowPage(
          maxWidth: 760,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_hero(withStats: true), const SizedBox(height: 10), _templateTip()]))),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedDelegate(height: 74, color: bg, child: _dayTabs()),
              ),
              if (day != null)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, barBottom + 96),
                  sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_dayPanel(_selected, day), const SizedBox(height: 18), _deleteTile()])),
                ),
            ],
          ),
        ),
      ),
      Positioned(left: 16, right: 16, bottom: barBottom, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 728), child: _saveBar()))),
    ]);
  }

  // ------------------------------------------------------------------ day tabs

  /// Explains the template button: pick one to fill the days, or fill the plan first and save it as a template.
  Widget _templateTip() {
    final hasContent = _days.any((d) => d.exercises.isNotEmpty);
    final hint = Theme.of(context).hintColor;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _busy ? null : _openTemplates,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.bookmarks_outlined, size: 20, color: brand),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(style: TextStyle(fontSize: 12.5, color: hint, height: 1.35), children: [
                const TextSpan(text: 'Template workout. ', style: TextStyle(fontWeight: FontWeight.w800, color: brand)),
                TextSpan(
                  text: hasContent
                      ? 'Ketuk ikon template untuk menyimpan plan ini sebagai template, atau memakai template lain.'
                      : 'Ketuk ikon template untuk mengisi plan dari template. Belum ada template? Tambahkan latihan ke plan dulu, lalu buka ikon template dan pilih "Simpan plan ini sebagai template".',
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _dayTabs() => Row(children: [
    Expanded(child: _dayList()),
    IconButton(tooltip: 'Template workout', onPressed: _busy ? null : _openTemplates, icon: const Icon(Icons.bookmarks_outlined)),
    _dayMenu(),
    const SizedBox(width: 6),
  ]);

  /// Add / remove a day. A menu instead of buttons in the tab strip, so it still fits a narrow phone screen.
  Widget _dayMenu() {
    final day = _days.isEmpty ? null : _days[_selected];
    final canRemove = day != null && _days.length > 1 && !day.inUse;
    final removeWhy = day == null ? '' : (_days.length <= 1 ? 'Plan minimal punya 1 hari' : (day.inUse ? 'Sudah dipakai sesi' : ''));
    return PopupMenuButton<String>(
      tooltip: 'Kelola hari',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (v) => v == 'add' ? _addDay() : _removeDay(_selected),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'add',
          enabled: _canAddDay,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.add_circle_outline_rounded),
            title: const Text('Tambah hari'),
            subtitle: _canAddDay ? null : Text('Maksimal $_maxDays hari'),
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          enabled: canRemove,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_outline_rounded, color: canRemove ? const Color(0xFFDC2626) : null),
            title: Text('Hapus hari ini', style: TextStyle(color: canRemove ? const Color(0xFFDC2626) : null)),
            subtitle: removeWhy.isEmpty ? null : Text(removeWhy),
          ),
        ),
      ],
    );
  }

  Widget _dayList() => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
    itemCount: _days.length,
    separatorBuilder: (_, _) => const SizedBox(width: 8),
    itemBuilder: (context, i) {
      final d = _days[i];
      final on = i == _selected;
      final color = _dayColors[i % _dayColors.length];
      final empty = d.exercises.isEmpty;
      final title = d.name.text.trim().isEmpty ? 'Hari ${i + 1}' : d.name.text.trim();
      return GestureDetector(
        onTap: () => setState(() => _selected = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minWidth: 96, maxWidth: 190),
          padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
          decoration: BoxDecoration(
            gradient: on ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, color.withValues(alpha: .75)]) : null,
            color: on ? null : Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(18),
            border: on ? null : Border.all(color: Theme.of(context).dividerColor),
            boxShadow: on ? [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 14, offset: const Offset(0, 6))] : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: 32,
              width: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? Colors.white.withValues(alpha: .22) : color.withValues(alpha: .12), shape: BoxShape.circle),
              child: Text('${i + 1}', style: TextStyle(color: on ? Colors.white : color, fontWeight: FontWeight.w900, fontSize: 14)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Colors.white : null)),
                Text(empty ? 'Kosong' : '${d.exercises.length} latihan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: on ? Colors.white70 : (empty ? amber : Theme.of(context).hintColor))),
              ]),
            ),
          ]),
        ),
      );
    },
  );

  // ------------------------------------------------------------------ selected day

  InputDecoration _field(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: brand.withValues(alpha: .05),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    counterText: '',
  );

  Widget _dayPanel(int index, _Day day) {
    final hint = Theme.of(context).hintColor;
    final color = _dayColors[index % _dayColors.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Column(
        key: ValueKey('day-${day.id}-$index'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  height: 42,
                  width: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
                  child: Text('${index + 1}', style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: day.name,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() => _dirty = true),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: -.2),
                    decoration: InputDecoration(hintText: 'Nama hari (mis. Push / Dada & Triceps)', counterText: '', border: InputBorder.none, isDense: true, hintStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: hint)),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _StatChip(Icons.format_list_numbered_rounded, '${day.exercises.length}', 'latihan', brand),
                const SizedBox(width: 8),
                _StatChip(Icons.layers_rounded, '${day.totalSets}', 'set', violet),
                const SizedBox(width: 8),
                _StatChip(Icons.timer_outlined, day.estimatedMinutes == 0 ? '-' : '≈${day.estimatedMinutes}', 'menit', emerald),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          if (day.exercises.isEmpty)
            _EmptyDay(onAdd: () => _pickExercise(day))
          else ...[
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (a, b) => _reorder(day, a, b),
              proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 8, shadowColor: Colors.black38, borderRadius: BorderRadius.circular(22), child: child),
              children: [
                for (var i = 0; i < day.exercises.length; i++)
                  Padding(
                    key: ObjectKey(day.exercises[i]),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _exerciseCard(day, i),
                  ),
              ],
            ),
            _AddExerciseButton(onTap: () => _pickExercise(day)),
          ],
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.all(14),
            child: TextField(controller: day.notes, maxLines: 3, minLines: 2, maxLength: 1000, onChanged: (_) => _touch(), decoration: _field('Catatan hari ini (opsional)', hint: 'Mis. fokus teknik, tempo lambat…')),
          ),
          const SizedBox(height: 12),
          Row(children: [
            if (index > 0)
              Expanded(child: OutlinedButton.icon(onPressed: () => setState(() => _selected = index - 1), icon: const Icon(Icons.arrow_back_rounded, size: 18), label: Text('Hari $index')))
            else
              const Spacer(),
            const SizedBox(width: 10),
            if (index < _days.length - 1)
              Expanded(child: OutlinedButton.icon(onPressed: () => setState(() => _selected = index + 1), icon: const Icon(Icons.arrow_forward_rounded, size: 18), label: Text('Hari ${index + 2}'), iconAlignment: IconAlignment.end))
            else
              const Spacer(),
          ]),
        ],
      ),
    );
  }

  Widget _exerciseCard(_Day day, int i) {
    final e = day.exercises[i];
    final hint = Theme.of(context).hintColor;
    return Panel(
      padding: const EdgeInsets.fromLTRB(8, 12, 12, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ReorderableDragStartListener(
            index: i,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: Icon(Icons.drag_indicator_rounded, color: hint)),
          ),
          Container(
            height: 28,
            width: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: brand.withValues(alpha: .12), shape: BoxShape.circle),
            child: Text('${i + 1}', style: const TextStyle(color: brand, fontWeight: FontWeight.w900, fontSize: 12.5)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _pickExercise(day, replace: e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, height: 1.2)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.swap_horiz_rounded, size: 14, color: hint),
                    const SizedBox(width: 3),
                    Flexible(child: Text('Ketuk untuk ganti latihan', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 11.5))),
                  ]),
                ]),
              ),
            ),
          ),
          IconButton(tooltip: 'Hapus latihan', onPressed: () => _removeExercise(day, i), icon: const Icon(Icons.close_rounded), color: hint, visualDensity: VisualDensity.compact),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              flex: 5,
              child: _Labeled('SET', _Stepper(controller: e.sets, min: 1, max: 20, onChanged: () => setState(() => _dirty = true))),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: _Labeled(
                'REPETISI',
                TextField(
                  controller: e.reps,
                  maxLength: 30,
                  textAlign: TextAlign.center,
                  onChanged: (_) => _touch(),
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  decoration: _field('', hint: '10 / 8-12').copyWith(contentPadding: const EdgeInsets.symmetric(vertical: 12), labelText: null),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: _Labeled('ISTIRAHAT ANTAR SET', _RestChips(controller: e.rest, onChanged: () => setState(() => _dirty = true))),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: e.showNotes
              ? TextField(controller: e.notes, maxLength: 500, maxLines: 2, minLines: 1, onChanged: (_) => _touch(), decoration: _field('Catatan latihan', hint: 'Tempo, beban, teknik…'))
              : Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => e.showNotes = true),
                    icon: const Icon(Icons.edit_note_rounded, size: 20),
                    label: const Text('Tambah catatan'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
                  ),
                ),
        ),
      ]),
    );
  }

  /// Plan-level action, kept visible at the end of the page (also in the app bar menu).
  Widget _deleteTile() => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
    decoration: BoxDecoration(color: rose.withValues(alpha: .06), borderRadius: BorderRadius.circular(20), border: Border.all(color: rose.withValues(alpha: .25))),
    child: Row(children: [
      const IconChip(Icons.delete_outline_rounded, color: rose, size: 42),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Hapus workout plan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
          const SizedBox(height: 2),
          Text('Seluruh hari dan latihan dihapus. Langganan kembali berbasis sesi.', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, height: 1.3)),
        ]),
      ),
      const SizedBox(width: 8),
      OutlinedButton(
        onPressed: _busy ? null : _delete,
        style: OutlinedButton.styleFrom(foregroundColor: rose, side: BorderSide(color: rose.withValues(alpha: .5)), minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 14)),
        child: const Text('Hapus plan'),
      ),
    ]),
  );

  // ------------------------------------------------------------------ save bar

  Widget _saveBar() {
    final hint = Theme.of(context).hintColor;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(children: [
        Expanded(
          child: Row(children: [
            AnimatedContainer(duration: const Duration(milliseconds: 200), height: 9, width: 9, decoration: BoxDecoration(color: _dirty ? amber : emerald, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(_dirty ? 'Perubahan belum disimpan' : 'Semua perubahan tersimpan', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _dirty ? const Color(0xFFB45309) : hint)),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_rounded),
          label: const Text('Simpan'),
          style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 20)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------------------------- editor widgets

class _PinnedDelegate extends SliverPersistentHeaderDelegate {
  _PinnedDelegate({required this.height, required this.color, required this.child});
  final double height;
  final Color color;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
    color: color,
    child: child,
  );

  @override
  bool shouldRebuild(_PinnedDelegate old) => true;
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1, letterSpacing: -.5)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.icon, this.value, this.label, this.color);
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: value, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 15)),
              TextSpan(text: ' $label', style: TextStyle(color: color.withValues(alpha: .85), fontWeight: FontWeight.w700, fontSize: 11.5)),
            ])),
          ),
        ),
      ]),
    ),
  );
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.child);
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 6),
      child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: .8, color: Theme.of(context).hintColor)),
    ),
    child,
  ]);
}

/// − 3 + control bound to a text controller (the controller stays the single source of truth for saving).
class _Stepper extends StatelessWidget {
  const _Stepper({required this.controller, required this.min, required this.max, required this.onChanged});
  final TextEditingController controller;
  final int min;
  final int max;
  final VoidCallback onChanged;

  int get _value => (int.tryParse(controller.text.trim()) ?? min).clamp(min, max);

  void _set(int v) {
    controller.text = '${v.clamp(min, max)}';
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, bool enabled, VoidCallback onTap, String tip) => Material(
      color: enabled ? brand.withValues(alpha: .12) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: SizedBox(height: 44, width: 44, child: Tooltip(message: tip, child: Icon(icon, color: enabled ? brand : Theme.of(context).disabledColor))),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: brand.withValues(alpha: .05), borderRadius: BorderRadius.circular(15)),
      child: Row(children: [
        button(Icons.remove_rounded, _value > min, () => _set(_value - 1), 'Kurangi set'),
        Expanded(child: Text('$_value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
        button(Icons.add_rounded, _value < max, () => _set(_value + 1), 'Tambah set'),
      ]),
    );
  }
}

/// Rest between sets: quick presets plus the current custom value and an "other" entry.
class _RestChips extends StatelessWidget {
  const _RestChips({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  static const presets = [30, 45, 60, 90, 120];

  Future<void> _other(BuildContext context) async {
    final field = TextEditingController(text: controller.text);
    final v = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Istirahat (detik)'),
        content: TextField(controller: field, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Mis. 75', suffixText: 'detik')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(field.text.trim())), child: const Text('Pakai')),
        ],
      ),
    );
    field.dispose();
    if (v == null) return;
    controller.text = '${v.clamp(0, 3600)}';
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse(controller.text.trim()) ?? 0;
    final custom = !presets.contains(current);
    Widget chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: on ? Colors.white : null),
      selectedColor: brand,
      backgroundColor: brand.withValues(alpha: .06),
      onSelected: (_) => onTap(),
    );
    return Wrap(spacing: 6, runSpacing: 4, children: [
      for (final p in presets)
        chip('$p dtk', current == p, () {
          controller.text = '$p';
          onChanged();
        }),
      if (custom) chip('$current dtk', true, () => _other(context)),
      chip(custom ? 'Ubah' : 'Lainnya', false, () => _other(context)),
    ]);
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onAdd,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(color: amber.withValues(alpha: .08), borderRadius: BorderRadius.circular(22), border: Border.all(color: amber.withValues(alpha: .35), width: 1.5)),
        child: Column(children: [
          const IconChip(Icons.fitness_center_rounded, color: amber, size: 52, filled: true),
          const SizedBox(height: 12),
          const Text('Hari ini belum punya latihan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 4),
          Text('Pilih latihan dari katalog untuk memulai.', style: TextStyle(color: hint, fontSize: 12.5)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add_rounded), label: const Text('Tambah latihan'), style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 44))),
        ]),
      ),
    );
  }
}

class _AddExerciseButton extends StatelessWidget {
  const _AddExerciseButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Container(
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: brand.withValues(alpha: .45), width: 1.6), color: brand.withValues(alpha: .05)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.add_circle_outline_rounded, color: brand),
        SizedBox(width: 8),
        Text('Tambah latihan', style: TextStyle(color: brand, fontWeight: FontWeight.w900, fontSize: 14.5)),
      ]),
    ),
  );
}

// ---------------------------------------------------------------------------------------------- exercise picker

/// Searchable exercise catalogue grouped by muscle group, with a filter per group.
class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker({required this.groups, this.replacing});
  final List<Map<String, dynamic>> groups;
  final String? replacing;

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  static const _palette = [violet, brand, emerald, amber, rose, cyan, Color(0xFFDB2777)];
  String _q = '';
  String? _group;

  Color _colorOf(String group) {
    final i = widget.groups.indexWhere((g) => str(g['group']) == group);
    return _palette[(i < 0 ? 0 : i) % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final names = [for (final g in widget.groups) str(g['group'])];
    final groups = <Map<String, dynamic>>[
      for (final g in widget.groups)
        if (_group == null || _group == str(g['group']))
          {
            'group': g['group'],
            'items': asList(g['items']).map(asMap).where((e) => _q.isEmpty || pick(e, ['name']).toLowerCase().contains(_q)).toList(),
          },
    ].where((g) => (g['items'] as List).isNotEmpty).toList();
    final count = groups.fold<int>(0, (n, g) => n + (g['items'] as List).length);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .88),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const IconChip(Icons.fitness_center_rounded, filled: true, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.replacing == null ? 'Pilih latihan' : 'Ganti latihan', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text(widget.replacing == null ? '$count latihan tersedia' : 'Mengganti “${widget.replacing}”', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              decoration: InputDecoration(hintText: 'Cari latihan…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: brand.withValues(alpha: .05), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
            ),
            if (names.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: const Text('Semua'), selected: _group == null, onSelected: (_) => setState(() => _group = null))),
                  for (final n in names)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: Text(n), selected: _group == n, onSelected: (_) => setState(() => _group = _group == n ? null : n)),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 4),
            Flexible(
              child: groups.isEmpty
                  ? const EmptyBox('Latihan tidak ditemukan.', icon: Icons.search_off_rounded)
                  : ListView(shrinkWrap: true, children: [
                      for (final g in groups) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
                          child: Row(children: [
                            Container(height: 8, width: 8, decoration: BoxDecoration(color: _colorOf(str(g['group'])), shape: BoxShape.circle)),
                            const SizedBox(width: 8),
                            Text(str(g['group']).toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: .8, color: hint)),
                            const SizedBox(width: 6),
                            Text('${(g['items'] as List).length}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hint.withValues(alpha: .7))),
                          ]),
                        ),
                        for (final e in (g['items'] as List).cast<Map<String, dynamic>>())
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: _colorOf(str(g['group'])).withValues(alpha: .06),
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => Navigator.pop(context, e),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(children: [
                                    IconChip(Icons.fitness_center_rounded, color: _colorOf(str(g['group'])), size: 40),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(pick(e, ['name']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                        const SizedBox(height: 2),
                                        Text('${toNum(e['sets']).toInt()} set • ${pick(e, ['reps'], '10')} repetisi', style: TextStyle(color: hint, fontSize: 12)),
                                      ]),
                                    ),
                                    Icon(widget.replacing == null ? Icons.add_circle_rounded : Icons.swap_horiz_rounded, color: _colorOf(str(g['group']))),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}
