import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Opens the panel of a workout-plan session. Resolves to true when the session was finished or marked
/// as not finished (so the list should reload).
Future<bool?> showSessionWorkoutPanel(BuildContext context, Map<String, dynamic> session, {VoidCallback? onChanged}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => SessionWorkoutPanel(session: session, onChanged: onChanged),
);

/// Leading whole number of a plan value such as "12" or "8-12" (the session log stores whole numbers only).
int? planInt(dynamic v) {
  final m = RegExp(r'\d+').firstMatch(str(v));
  return m == null ? null : int.tryParse(m.group(0)!);
}

/// A body of the `complete` call: the exercises that were ticked off (with the seconds each one took when it
/// was timed), plus the trainer's note.
Map<String, dynamic> completionBody(List<Map<String, dynamic>> exercises, Set<int> done, String note, {Map<int, int> seconds = const {}}) => {
  if (note.trim().isNotEmpty) 'session_notes': note.trim(),
  if (done.isNotEmpty)
    'exercises': [
      for (final e in exercises)
        if (done.contains(toNum(e['exercise_id']).toInt()))
          {
            'gym_exercise_id': toNum(e['exercise_id']).toInt(),
            if (planInt(e['sets']) != null && planInt(e['sets'])! > 0) 'sets': planInt(e['sets']),
            if (planInt(e['reps']) != null && planInt(e['reps'])! > 0) 'reps': planInt(e['reps']),
            if (double.tryParse(str(e['weight'])) != null) 'weight': double.parse(str(e['weight'])),
            if ((seconds[toNum(e['exercise_id']).toInt()] ?? 0) >= 1) 'duration_seconds': seconds[toNum(e['exercise_id']).toInt()],
          },
    ],
};

dynamic dayId(Map<String, dynamic> panel) => asMap(panel['workout_day'])['id'];

class SessionWorkoutPanel extends StatefulWidget {
  const SessionWorkoutPanel({super.key, required this.session, this.onChanged});
  final Map<String, dynamic> session;

  /// Called when the session itself changed (started), so the list behind the panel can reload.
  final VoidCallback? onChanged;

  @override
  State<SessionWorkoutPanel> createState() => _SessionWorkoutPanelState();
}

class _SessionWorkoutPanelState extends State<SessionWorkoutPanel> {
  Map<String, dynamic>? _data;
  Object? _error;
  final _done = <int>{};
  final _started = <int, DateTime>{}; // exercises being done right now, with their start time
  final _seconds = <int, int>{}; // how long each finished exercise took
  Timer? _tick;
  final _note = TextEditingController();
  bool _busy = false;

  int get _id => toNum(widget.session['id']).toInt();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final res = await Session.instance.api.get('/trainer/sessions/$_id/workout');
      final d = asMap(res['data']);
      if (!mounted) return;
      setState(() {
        _data = d;
        _done
          ..clear()
          ..addAll([for (final e in asList(d['exercises']).map(asMap)) if (e['done'] == true) toNum(e['exercise_id']).toInt()]);
        if (_note.text.isEmpty) _note.text = str(d['notes']);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<Map<String, dynamic>> get _exercises => asList(_data?['exercises']).map(asMap).toList();
  bool get _open => const {'scheduled', 'in_progress'}.contains(str(_data?['status']));

  int _idOf(Map<String, dynamic> e) => toNum(e['exercise_id']).toInt();

  /// "Mulai" on an exercise. The first one also starts the session itself when it is still scheduled.
  Future<void> _startExercise(Map<String, dynamic> e) async {
    if (str(_data?['status']) == 'scheduled') {
      setState(() => _busy = true);
      final res = await runAction(context, () => Session.instance.api.post('/trainer/sessions/$_id/start'), success: 'Sesi dimulai.');
      if (!mounted) return;
      setState(() => _busy = false);
      if (res == null) return;
      setState(() => _data = {...?_data, 'status': 'in_progress'});
      widget.onChanged?.call();
    }
    setState(() {
      _done.remove(_idOf(e));
      _seconds.remove(_idOf(e));
      _started[_idOf(e)] = DateTime.now();
    });
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_started.isEmpty) {
        _tick?.cancel();
        _tick = null;
      } else {
        setState(() {});
      }
    });
  }

  /// "Selesai" on an exercise that was started: ticks it off and keeps how long it took.
  void _finishExercise(Map<String, dynamic> e) {
    final id = _idOf(e);
    final began = _started.remove(id);
    setState(() {
      _done.add(id);
      if (began != null) _seconds[id] = DateTime.now().difference(began).inSeconds;
      if (_started.isEmpty) {
        _tick?.cancel();
        _tick = null;
      }
    });
  }

  /// Switches the plan day this session trains. Ticks and timers of the previous day are dropped.
  Future<void> _changeDay(Map<String, dynamic> day) async {
    final current = toNum(asMap(_data?['workout_day'])['id']).toInt();
    final id = toNum(day['id']).toInt();
    if (id == current || _busy) return;
    if (_done.isNotEmpty || _started.isNotEmpty) {
      final ok = await confirm(context, 'Ganti hari latihan', 'Centang dan waktu latihan yang sudah berjalan akan dikosongkan. Lanjutkan?', action: 'Ganti hari');
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.post('/trainer/sessions/$_id/workout-day', body: {'workout_day_id': id}), success: 'Hari latihan diganti ke ${pick(day, ['name'])}.');
    if (!mounted) return;
    if (res != null) {
      _started.clear();
      _seconds.clear();
      _tick?.cancel();
      _tick = null;
      await _load();
      widget.onChanged?.call();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish() async {
    final all = _exercises;
    final missing = all.length - _done.length;
    if (missing > 0 && all.isNotEmpty) {
      final ok = await confirm(context, 'Selesaikan sesi', '$missing dari ${all.length} latihan belum dicentang. Tetap tandai sesi ini selesai?', action: 'Ya, selesai');
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.post('/trainer/sessions/$_id/complete', body: completionBody(all, _done, _note.text, seconds: _seconds)), success: 'Sesi selesai.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res != null) Navigator.pop(context, true);
  }

  Future<void> _notFinished() async {
    final reason = await _askReason(context, str(_data?['client_name']));
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final res = await runAction(context, () => Session.instance.api.post('/trainer/sessions/$_id/incomplete', body: {'reason': reason}), success: 'Sesi ditandai tidak selesai.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) return Padding(padding: const EdgeInsets.only(bottom: 24), child: ErrorBox('$_error', onRetry: _load));
    final d = _data;
    if (d == null) return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
    final hint = Theme.of(context).hintColor;
    final all = _exercises;
    final status = str(d['status']);
    final progress = all.isEmpty ? 0.0 : _done.length / all.length;
    final dayName = pick(asMap(d['workout_day']), ['name']);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          children: [
            Row(children: [
              Avatar(name: pick(d, ['client_name'], '?'), photo: widget.session['client_photo'] ?? asMap(widget.session['member'])['avatar'], size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pick(d, ['client_name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  Text([if (dayName.isNotEmpty) dayName, '${Fmt.date(d['scheduled_date'], pattern: 'EEE, d MMM')} ${str(d['start_time'])}'.trim()].join(' • '), style: TextStyle(fontSize: 12.5, color: hint)),
                ]),
              ),
              StatusChip(status),
            ]),
            const SizedBox(height: 16),
            if (_open && asList(d['days']).length > 1) ...[
              const Text('Hari latihan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              SizedBox(
                height: 42,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final day in asList(d['days']).map(asMap))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${toNum(day['day_number']).toInt()}. ${pick(day, ['name'])}'),
                        selected: toNum(day['id']).toInt() == toNum(dayId(d)).toInt(),
                        onSelected: _busy ? null : (_) => _changeDay(day),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            if (status == 'incomplete' && str(d['incomplete_reason']).isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline_rounded, color: amber, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Alasan tidak selesai', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text(str(d['incomplete_reason']), style: const TextStyle(fontSize: 13.5)),
                    ]),
                  ),
                ]),
              ),
            Row(children: [
              const Expanded(child: Text('Latihan hari ini', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900))),
              if (all.isNotEmpty) Text('${_done.length}/${all.length}', style: const TextStyle(fontWeight: FontWeight.w900, color: brand)),
              if (_open && all.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() {
                    if (_done.length == all.length) {
                      _done.clear();
                    } else {
                      _done.addAll([for (final e in all) toNum(e['exercise_id']).toInt()]);
                    }
                  }),
                  child: Text(_done.length == all.length ? 'Kosongkan' : 'Centang semua'),
                ),
            ]),
            if (all.isNotEmpty) ...[
              const SizedBox(height: 6),
              ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: brand.withValues(alpha: .12), color: progress >= 1 ? const Color(0xFF16A34A) : brand)),
            ],
            const SizedBox(height: 10),
            if (all.isEmpty)
              Panel(child: EmptyBox('Belum ada latihan di plan hari ini', icon: Icons.fitness_center_rounded, hint: 'Isi latihan hari ini di menu Workout Plan, atau langsung tandai sesinya.'))
            else
              for (final e in all)
                _ExerciseTile(
                  e,
                  checked: _done.contains(_idOf(e)),
                  startedAt: _started[_idOf(e)],
                  tookSeconds: _seconds[_idOf(e)],
                  enabled: _open && !_busy,
                  onChanged: (v) => setState(() {
                    if (v) {
                      _done.add(_idOf(e));
                    } else {
                      _done.remove(_idOf(e));
                      _seconds.remove(_idOf(e));
                    }
                    _started.remove(_idOf(e));
                  }),
                  onStart: () => _startExercise(e),
                  onFinish: () => _finishExercise(e),
                ),
            if (_open) ...[
              const SizedBox(height: 14),
              TextField(controller: _note, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'Catatan sesi (opsional)', hintText: 'Perkembangan, keluhan, fokus sesi berikutnya')),
            ],
          ],
        ),
      ),
      if (_open)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _notFinished,
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFDC2626), side: const BorderSide(color: Color(0xFFDC2626))),
                  icon: const Icon(Icons.highlight_off_rounded),
                  label: const Text('Tidak selesai'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _finish,
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                  icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_circle_rounded),
                  label: const Text('Selesai'),
                ),
              ),
            ]),
          ),
        )
      else
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))))),
    ]);
  }
}

/// Asks why a session was not finished; null when the trainer backs out. A reason is required.
Future<String?> _askReason(BuildContext context, String who) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(who.isEmpty ? 'Sesi tidak selesai?' : 'Sesi $who tidak selesai?'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          onChanged: (_) => setLocal(() {}),
          decoration: const InputDecoration(labelText: 'Alasan tidak selesai', hintText: 'Mis. klien cedera / kelelahan / waktu habis'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kembali')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            onPressed: c.text.trim().length < 3 ? null : () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Tandai tidak selesai'),
          ),
        ],
      ),
    ),
  );
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile(this.e, {required this.checked, required this.enabled, required this.onChanged, required this.onStart, required this.onFinish, this.startedAt, this.tookSeconds});
  final Map<String, dynamic> e;
  final bool checked;
  final bool enabled;
  final DateTime? startedAt; // set while the exercise is being done
  final int? tookSeconds; // set once a timed exercise is finished
  final ValueChanged<bool> onChanged;
  final VoidCallback onStart;
  final VoidCallback onFinish;

  static String clock(int seconds) => '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final sets = str(e['sets']), reps = str(e['reps']), weight = str(e['weight']), rest = str(e['rest_seconds']);
    final detail = [
      if (sets.isNotEmpty && reps.isNotEmpty) '$sets × $reps' else if (sets.isNotEmpty) '$sets set' else if (reps.isNotEmpty) '$reps reps',
      if (weight.isNotEmpty && weight != '0') '$weight kg',
      if (rest.isNotEmpty && rest != '0') 'istirahat $rest dtk',
    ].join(' • ');
    final active = startedAt != null && !checked;
    final elapsed = active ? DateTime.now().difference(startedAt!).inSeconds : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: checked ? const Color(0xFF16A34A).withValues(alpha: .09) : (active ? brand.withValues(alpha: .09) : Theme.of(context).cardColor),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? () => onChanged(!checked) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(checked ? Icons.check_circle_rounded : (active ? Icons.play_circle_fill_rounded : Icons.radio_button_unchecked_rounded), color: checked ? const Color(0xFF16A34A) : (active ? brand : hint), size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pick(e, ['name'], 'Latihan'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, decoration: checked ? TextDecoration.lineThrough : null, decorationColor: hint)),
                  if (detail.isNotEmpty) Text(detail, style: TextStyle(fontSize: 12.5, color: hint)),
                  if (active) Text('Berlangsung ${clock(elapsed)}', style: const TextStyle(fontSize: 12.5, color: brand, fontWeight: FontWeight.w800)),
                  if (checked && (tookSeconds ?? 0) > 0) Text('Selesai dalam ${clock(tookSeconds!)}', style: const TextStyle(fontSize: 12, color: Color(0xFF16A34A), fontWeight: FontWeight.w700)),
                ]),
              ),
              if (enabled && !checked) ...[
                const SizedBox(width: 8),
                if (active)
                  FilledButton(
                    onPressed: onFinish,
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white, minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                    child: const Text('Selesai'),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: onStart,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text('Mulai'),
                  ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
