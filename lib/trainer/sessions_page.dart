import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/reschedule_sheet.dart';
import 'assessment_sheet.dart';
import 'clients_page.dart' show PlanState, clientPlan;
import 'home_page.dart';
import 'session_workout_panel.dart';

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  String _status = '';
  int _version = 0;

  /// Member reschedule requests waiting for this trainer (kept separate so a failure never hides the sessions).
  List<Map<String, dynamic>> _requests = [];

  Future<List<Map<String, dynamic>>> _load() async {
    final api = Session.instance.api;
    final res = await api.get('/trainer/sessions');
    try {
      final r = await api.get('/trainer/reschedule-requests');
      _requests = asList(r['data']).map(asMap).toList();
    } catch (_) {
      _requests = [];
    }
    return asList(res['data']).map(asMap).toList();
  }

  Future<void> _reschedule(Map<String, dynamic> s) async {
    final start = DateTime.tryParse(str(s['start_time']))?.toLocal() ?? DateTime.now().add(const Duration(days: 1));
    final done = await showRescheduleSheet(
      context,
      title: 'Jadwal ulang sesi',
      subject: '${sessionClientName(s) == '-' ? 'Klien' : sessionClientName(s)} • ${sessionPackageName(s).isEmpty ? 'Private training' : sessionPackageName(s)}',
      currentDate: start,
      currentTime: TimeOfDay.fromDateTime(start),
      successMessage: 'Sesi dijadwal ulang. Klien diberi tahu.',
      notice: str(s['training_mode']) == 'workout' ? 'Hari latihan pada workout plan tetap sama, hanya jadwalnya yang pindah.' : null,
      submit: (date, time, reason) => Session.instance.api.post('/trainer/sessions/${s['id']}/reschedule', body: {'scheduled_date': date, 'scheduled_start_time': time, if (reason.isNotEmpty) 'reason': reason}),
    );
    if (done && mounted) setState(() => _version++);
  }

  Future<void> _answer(Map<String, dynamic> r, bool approve) async {
    String note = '';
    if (approve) {
      if (!await confirm(context, 'Setujui jadwal ulang', 'Pindahkan sesi ${pick(r, ['client'], 'klien')} ke ${Fmt.date(r['date'])} ${r['start_time']}?', action: 'Setujui')) return;
    } else {
      final c = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tolak permintaan'),
          content: TextField(controller: c, maxLines: 2, maxLength: 500, decoration: const InputDecoration(hintText: 'Alasan penolakan (opsional)')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tolak'))],
        ),
      );
      note = c.text.trim();
      c.dispose();
      if (ok != true) return;
    }
    if (!mounted) return;
    final res = await runAction(
      context,
      () => Session.instance.api.post('/trainer/reschedule-requests/${r['id']}/${approve ? 'approve' : 'reject'}', body: approve ? null : {'note': note}),
      success: approve ? 'Jadwal sesi diperbarui.' : 'Permintaan ditolak.',
    );
    if (res != null && mounted) setState(() => _version++);
  }

  Future<void> _act(Map<String, dynamic> s, String action, String label) async {
    final who = sessionClientName(s);
    final name = who == '-' ? 'ini' : who;
    Map<String, dynamic>? body;
    if (action == 'cancel') {
      // The API requires a reason for a cancellation, so ask for it instead of sending nothing.
      final reason = await _askReason(name);
      if (reason == null) return;
      body = {'reason': reason};
    } else if (!await confirm(context, label, '$label sesi $name?', action: label)) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () => Session.instance.api.post('/trainer/sessions/${s['id']}/$action', body: body), success: action == 'cancel' ? 'Sesi dibatalkan.' : 'Sesi diperbarui.');
    if (ok != null && mounted) setState(() => _version++);
  }

  /// Asks why a session is cancelled; null when the trainer backs out.
  Future<String?> _askReason(String who) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Batalkan sesi $who?'),
          content: TextField(
            controller: c,
            autofocus: true,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setLocal(() {}),
            decoration: const InputDecoration(labelText: 'Alasan pembatalan', hintText: 'Mis. klien berhalangan hadir'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kembali')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: c.text.trim().isEmpty ? null : () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('Batalkan sesi'),
            ),
          ],
        ),
      ),
    ); // the controller is left to the GC: disposing it now would break the dialog's closing animation
  }

  Future<void> _openWorkout(Map<String, dynamic> s) async {
    final changed = await showSessionWorkoutPanel(context, s, onChanged: () {
      if (mounted) setState(() => _version++);
    });
    if (changed == true && mounted) setState(() => _version++);
  }

  Future<void> _create() async {
    final api = Session.instance.api;
    final res = await runAction(context, () => api.get('/trainer/clients', query: {'status': 'active'}));
    if (res == null || !mounted) return;
    final all = asList(res['data']).map(asMap).toList();
    // A session is planned from the client's assessment: only assessed clients are offered.
    // The others stay reachable from the picker, where their assessment can be recorded on the spot.
    final clients = all.where((c) => c['has_assessment'] != false).toList();
    final unassessed = all.where((c) => c['has_assessment'] == false).toList();
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _CreateSessionSheet(clients: clients, unassessed: unassessed));
    if (created == true && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
    Positioned.fill(child: _content()),
    Positioned(
      right: 16,
      bottom: 104,
      child: FloatingActionButton(onPressed: _create, tooltip: 'Buat sesi', shape: const CircleBorder(), backgroundColor: brand, foregroundColor: Colors.white, child: const Icon(Icons.add_rounded)),
    ),
  ]);

  Widget _content() => AsyncBody<List<Map<String, dynamic>>>(
    key: ValueKey(_version),
    load: _load,
    builder: (context, all, reload) {
      int count(String st) => all.where((s) => str(s['status']) == st).length;
      final items = _status.isEmpty ? all : all.where((s) => str(s['status']) == _status).toList();
      return pageList(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), [
        _StatsHero(total: all.length, upcoming: count('scheduled') + count('in_progress'), done: count('completed'), cancelled: count('cancelled')),
        if (_requests.isNotEmpty) ...[
          const SizedBox(height: 14),
          _RequestsPanel(_requests, onAnswer: _answer),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in const {'': 'Semua', 'scheduled': 'Terjadwal', 'in_progress': 'Berlangsung', 'completed': 'Selesai', 'incomplete': 'Tidak selesai', 'cancelled': 'Dibatalkan'}.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(f.value), selected: _status == f.key, onSelected: (_) => setState(() => _status = f.key)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          Panel(
            child: all.isEmpty
                ? EmptyBox('Belum ada sesi', icon: Icons.event_available_rounded, hint: 'Jadwalkan sesi private training pertama untuk klien yang sudah diasesmen.', actionLabel: 'Buat sesi', onAction: _create)
                : EmptyBox('Tidak ada sesi dengan status ini', icon: Icons.filter_alt_off_rounded, hint: 'Coba pilih status lain di atas.', actionLabel: 'Tampilkan semua', actionIcon: Icons.list_rounded, onAction: () => setState(() => _status = '')),
          )
        else
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SessionTile(
                s,
                // A workout-plan session opens its panel: tick the exercises, finish it or say why it was not finished.
                onTap: str(s['training_mode']) == 'workout' ? () => _openWorkout(s) : null,
                footer: str(s['training_mode']) == 'workout' && const {'scheduled', 'in_progress'}.contains(str(s['status']))
                    ? FilledButton.tonalIcon(
                        onPressed: () => _openWorkout(s),
                        icon: Icon(str(s['status']) == 'in_progress' ? Icons.fitness_center_rounded : Icons.play_arrow_rounded),
                        label: Text(str(s['status']) == 'in_progress' ? 'Lanjutkan latihan' : 'Mulai latihan'),
                      )
                    : null,
                trailing: PopupMenuButton<String>(
                  onSelected: (v) => v == 'reschedule' ? _reschedule(s) : _act(s, v, v == 'start' ? 'Mulai' : v == 'complete' ? 'Selesaikan' : 'Batalkan'),
                  itemBuilder: (_) => [
                    if (str(s['status']) == 'scheduled') const PopupMenuItem(value: 'start', child: Text('Mulai')),
                    if (s['can_reschedule'] == true) const PopupMenuItem(value: 'reschedule', child: Text('Jadwalkan ulang')),
                    if (str(s['status']) == 'in_progress') const PopupMenuItem(value: 'complete', child: Text('Selesaikan')),
                    if (str(s['status']) == 'scheduled' || str(s['status']) == 'in_progress') const PopupMenuItem(value: 'cancel', child: Text('Batalkan')),
                  ],
                ),
              ),
            ),
      ]);
    },
  );
}

/// Bottom sheet: pick a client, then one of their active PT subscriptions, a date/time and create the session.
class _CreateSessionSheet extends StatefulWidget {
  const _CreateSessionSheet({required this.clients, this.unassessed = const []});
  final List<Map<String, dynamic>> clients;

  /// Active clients without an assessment: not selectable until one is recorded.
  final List<Map<String, dynamic>> unassessed;

  @override
  State<_CreateSessionSheet> createState() => _CreateSessionSheetState();
}

class _CreateSessionSheetState extends State<_CreateSessionSheet> {
  final _notes = TextEditingController();
  Map<String, dynamic>? _client;
  List<Map<String, dynamic>> _subs = [];
  List<Map<String, dynamic>> _types = [];
  int? _subId;
  int? _dayId;
  int? _typeId;
  int _duration = 60;
  DateTime _date = DateTime.now();
  TimeOfDay _time = TimeOfDay.now();
  bool _loadingSubs = false;
  bool _busy = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickClient() async {
    final c = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _ClientList(widget.clients, unassessed: widget.unassessed));
    if (c == null || !mounted) return;
    setState(() {
      _client = c;
      _subs = [];
      _subId = null;
      _loadingSubs = true;
    });
    final api = Session.instance.api;
    final res = await runAction(context, () async {
      final r = await Future.wait([
        api.get('/trainer/sessions/subscriptions-available', query: {'member_id': c['id']}),
        if (_types.isEmpty) api.get('/trainer/sessions/types'),
      ]);
      return r;
    });
    if (!mounted) return;
    setState(() {
      _loadingSubs = false;
      if (res != null) {
        _subs = asList(res[0]['data']).map(asMap).toList();
        if (_subs.isNotEmpty) _selectSub(toNum(_subs.first['id']).toInt());
        if (res.length > 1) _types = asList(res[1]['data']).map(asMap).toList();
      }
    });
  }

  Map<String, dynamic>? get _sub {
    for (final s in _subs) {
      if (toNum(s['id']).toInt() == _subId) return s;
    }
    return null;
  }

  /// Picks a package; Berbasis Workout packages preselect the plan day the next session should train.
  void _selectSub(int id) {
    _subId = id;
    final plan = _sub?['plan'];
    _dayId = plan == null ? null : toNum(asMap(plan)['suggested_day_id']).toInt();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date.isBefore(today) ? today : _date, firstDate: DateTime(today.year, today.month, today.day), lastDate: today.add(const Duration(days: 365)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) setState(() => _time = t);
  }

  Future<void> _save() async {
    if (_client == null || _subId == null) {
      toast(context, 'Pilih klien dan paket terlebih dahulu.', error: true);
      return;
    }
    final hh = _time.hour.toString().padLeft(2, '0'), mm = _time.minute.toString().padLeft(2, '0');
    final body = <String, dynamic>{
      'subscription_id': _subId,
      'scheduled_date': Fmt.ymd(_date),
      'scheduled_start_time': '$hh:$mm',
      'duration_minutes': _duration,
      if (_dayId != null) 'workout_day_id': _dayId,
      if (_typeId != null) 'session_type_id': _typeId,
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
    };
    setState(() => _busy = true);
    final ok = await runAction(context, () => Session.instance.api.post('/trainer/sessions', body: body), success: 'Sesi dibuat.');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const IconChip(Icons.event_available_rounded, filled: true, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Buat sesi baru', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text('Jadwalkan sesi private training', style: TextStyle(color: hint, fontSize: 12.5)),
                ]),
              ),
            ]),
            const _FieldLabel('Klien'),
            _PickTile(
              icon: Icons.person_rounded,
              title: _client == null ? 'Pilih klien' : pick(_client!, ['name'], '-'),
              subtitle: _client == null ? 'Ketuk untuk memilih' : pick(_client!, ['member_code']),
              leading: _client == null ? null : Avatar(name: pick(_client!, ['name'], '?'), photo: _client!['avatar'], size: 40),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickClient,
            ),
            if (_loadingSubs) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            if (_client != null && !_loadingSubs && _subs.isEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(14), border: Border.all(color: amber.withValues(alpha: .4))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_rounded, color: amber, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      switch (clientPlan(_client!).state) {
                        PlanState.sessionsUsedUp => 'Sesi paket PT klien ini sudah habis, jadi sesi baru belum bisa dibuat. Klien perlu memperpanjang atau membeli paket baru.',
                        PlanState.expired => 'Paket PT klien ini sudah kedaluwarsa, jadi sesi baru belum bisa dibuat.',
                        _ => 'Klien ini tidak punya paket PT aktif dengan sisa sesi, jadi sesi baru belum bisa dibuat.',
                      },
                      style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ),
                ]),
              ),
            ],
            if (_subs.isNotEmpty) ...[
              const _FieldLabel('Paket PT'),
              for (final sub in _subs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PickTile(
                    icon: Icons.workspace_premium_rounded,
                    title: pick(asMap(sub['package']), ['name'], 'Paket'),
                    subtitle: 'Sisa ${toNum(sub['remaining_sessions']).toInt()} sesi${str(sub['training_mode']) == 'workout' ? ' • Berbasis Workout' : ''}',
                    selected: _subId == toNum(sub['id']).toInt(),
                    trailing: _subId == toNum(sub['id']).toInt() ? const Icon(Icons.check_circle_rounded, color: brand) : Icon(Icons.circle_outlined, color: hint),
                    onTap: () => setState(() => _selectSub(toNum(sub['id']).toInt())),
                  ),
                ),
            ],
            if (_sub != null && _sub!['plan'] != null) ...[
              const _FieldLabel('Hari latihan'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final d in asList(asMap(_sub!['plan'])['days']).map(asMap))
                  ChoiceChip(
                    label: Text('${toNum(d['day_number']).toInt()}. ${pick(d, ['name'])} (${toNum(d['exercises']).toInt()})'),
                    selected: _dayId == toNum(d['id']).toInt(),
                    onSelected: (_) => setState(() => _dayId = toNum(d['id']).toInt()),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 2),
                child: Text('Hari berikutnya sudah dipilih otomatis sesuai urutan plan.', style: TextStyle(color: hint, fontSize: 12)),
              ),
            ] else if (_sub != null && _sub!['workout_no_plan'] == true) ...[
              const _FieldLabel('Hari latihan'),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
                child: const Text('Paket Berbasis Workout ini belum punya plan. Sesi tetap bisa dibuat, atau buat plan dulu di menu Workout Plan.', style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
            ],
            if (_types.isNotEmpty) ...[
              const _FieldLabel('Jenis sesi'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in _types)
                  ChoiceChip(
                    label: Text(pick(t, ['name'], '-')),
                    selected: _typeId == toNum(t['id']).toInt(),
                    onSelected: (v) => setState(() => _typeId = v ? toNum(t['id']).toInt() : null),
                  ),
              ]),
            ],
            const _FieldLabel('Waktu'),
            Row(children: [
              Expanded(child: _PickTile(compact: true, icon: Icons.event_rounded, title: Fmt.ymd(_date), subtitle: 'Tanggal', onTap: _pickDate)),
              const SizedBox(width: 10),
              Expanded(child: _PickTile(compact: true, icon: Icons.schedule_rounded, title: _time.format(context), subtitle: 'Jam mulai', onTap: _pickTime)),
            ]),
            const _FieldLabel('Durasi'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in const [30, 45, 60, 90, 120])
                ChoiceChip(label: Text('$m menit'), selected: _duration == m, onSelected: (_) => setState(() => _duration = m)),
            ]),
            const _FieldLabel('Catatan'),
            TextField(controller: _notes, maxLines: 2, maxLength: 1000, decoration: InputDecoration(hintText: 'Opsional, mis. fokus latihan', filled: true, fillColor: brand.withValues(alpha: .05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: _busy || _subId == null ? null : _save,
              icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_rounded),
              label: const Text('Buat sesi'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 0, 8),
    child: Text(text.toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: .8, color: Theme.of(context).hintColor)),
  );
}

/// Rounded selectable row used in the create-session sheet (client, package, date, time).
class _PickTile extends StatelessWidget {
  const _PickTile({required this.icon, required this.title, required this.onTap, this.subtitle, this.leading, this.trailing, this.selected = false, this.compact = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Material(
      color: selected ? brand.withValues(alpha: .08) : brand.withValues(alpha: .04),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(compact ? 12 : 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: selected ? brand : brand.withValues(alpha: .10), width: selected ? 1.6 : 1)),
          child: Row(children: [
            leading ?? IconChip(icon, size: compact ? 36 : 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12)),
              ]),
            ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}

class _ClientList extends StatefulWidget {
  const _ClientList(this.clients, {this.unassessed = const []});
  final List<Map<String, dynamic>> clients;
  final List<Map<String, dynamic>> unassessed;

  @override
  State<_ClientList> createState() => _ClientListState();
}

class _ClientListState extends State<_ClientList> {
  Widget _capsule(String text, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
      Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
    ]),
  );

  /// Right-hand capsules of the client's PT package: status ("Aktif", "Kedaluwarsa", "Sesi habis"…) and expiry date, left of the chevron.
  Widget _statusTrailing(Map<String, dynamic> c) {
    final plan = clientPlan(c);
    final endRaw = asMap(c['subscription'])['end_date'];
    final hasEnd = Fmt.parse(endRaw) != null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        _capsule(plan.label, plan.color),
        if (hasEnd) ...[
          const SizedBox(height: 4),
          _capsule(Fmt.date(endRaw, pattern: 'd MMM yyyy'), plan.color, icon: Icons.event_rounded),
        ],
      ]),
      const Icon(Icons.chevron_right_rounded),
    ]);
  }

  String _q = '';
  bool _missing = false; // showing the clients that still need an assessment

  /// Record the initial assessment of [c]; once saved the client is assessed, so it is picked right away.
  Future<void> _assess(Map<String, dynamic> c) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RecordProgressSheet(memberId: toNum(c['id']).toInt(), name: pick(c, ['name']), initialType: 'initial'),
    );
    if (saved == true && mounted) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final source = _missing ? widget.unassessed : widget.clients;
    final items = _q.isEmpty ? source : source.where((c) => pick(c, ['name']).toLowerCase().contains(_q)).toList();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconChip(_missing ? Icons.assignment_late_rounded : Icons.groups_rounded, color: _missing ? amber : brand, filled: true, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_missing ? 'Belum diasesmen' : 'Pilih klien', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text(_missing ? '${widget.unassessed.length} klien • ketuk untuk membuat asesmen' : '${widget.clients.length} klien sudah diasesmen', style: TextStyle(color: hint, fontSize: 12.5)),
                ]),
              ),
            ]),
            if (!_missing && widget.unassessed.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(color: amber.withValues(alpha: .12), borderRadius: BorderRadius.circular(16), border: Border.all(color: amber.withValues(alpha: .4))),
                child: Row(children: [
                  const Icon(Icons.assignment_late_rounded, color: amber, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${widget.unassessed.length} klien belum diasesmen dan tidak ditampilkan', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
                  PillLink('Lihat', icon: Icons.arrow_forward_rounded, onTap: () => setState(() {
                    _missing = true;
                    _q = '';
                  })),
                ]),
              ),
            ],
            if (_missing) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(onPressed: () => setState(() => _missing = false), icon: const Icon(Icons.arrow_back_rounded, size: 18), label: const Text('Klien yang sudah diasesmen')),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              decoration: InputDecoration(hintText: 'Cari klien…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: brand.withValues(alpha: .05), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: items.isEmpty
                  ? EmptyBox(source.isEmpty && !_missing ? 'Belum ada klien yang sudah diasesmen.' : 'Klien tidak ditemukan.', icon: Icons.group_off_outlined)
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _PickTile(
                        icon: Icons.person_rounded,
                        leading: Avatar(name: pick(items[i], ['name'], '?'), photo: items[i]['avatar'], size: 40),
                        title: pick(items[i], ['name'], '-'),
                        subtitle: pick(items[i], ['member_code']),
                        trailing: _missing
                            ? Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: amber.withValues(alpha: .15), borderRadius: BorderRadius.circular(99)), child: const Text('Buat asesmen', style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w800, fontSize: 11.5)))
                            : _statusTrailing(items[i]),
                        onTap: () => _missing ? _assess(items[i]) : Navigator.pop(context, items[i]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Gradient summary card: completion ring plus upcoming / done / cancelled breakdown.
class _StatsHero extends StatelessWidget {
  const _StatsHero({required this.total, required this.upcoming, required this.done, required this.cancelled});
  final int total;
  final int upcoming;
  final int done;
  final int cancelled;

  @override
  Widget build(BuildContext context) {
    final rate = total == 0 ? 0.0 : done / total;
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const GlassPill('Ringkasan sesi', icon: Icons.insights_rounded),
              const SizedBox(height: 12),
              Text('$total', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1, letterSpacing: -1)),
              const SizedBox(height: 4),
              const Text('Total sesi', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
          Ring(
            value: rate,
            size: 92,
            stroke: 9,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(rate * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1)),
              const Text('selesai', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _HeroStat(Icons.event_available_rounded, 'Terjadwal', upcoming)),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.check_circle_rounded, 'Selesai', done)),
          const SizedBox(width: 8),
          Expanded(child: _HeroStat(Icons.cancel_rounded, 'Batal', cancelled)),
        ]),
      ]),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Colors.white, size: 18),
      const SizedBox(height: 8),
      Text('$value', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700)),
    ]),
  );
}


/// Member reschedule requests waiting for the trainer's answer.
class _RequestsPanel extends StatelessWidget {
  const _RequestsPanel(this.items, {required this.onAnswer});
  final List<Map<String, dynamic>> items;
  final Future<void> Function(Map<String, dynamic> r, bool approve) onAnswer;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconChip(Icons.event_repeat_rounded, color: violet, size: 40),
          const SizedBox(width: 12),
          Expanded(child: Text('Permintaan jadwal ulang', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: violet.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
            child: Text('${items.length}', style: const TextStyle(color: violet, fontWeight: FontWeight.w900)),
          ),
        ]),
        for (final r in items) ...[
          const Divider(height: 24),
          Row(children: [
            Avatar(name: pick(r, ['client'], '?'), photo: r['client_photo'], size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pick(r, ['client'], 'Klien'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(pick(r, ['package'], 'Private training'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12)),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text('${Fmt.date(r['current_date'])} ${r['current_start_time']}  →  ${Fmt.date(r['date'])} ${r['start_time']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          if (str(r['reason']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('"${r['reason']}"', style: TextStyle(color: hint, fontSize: 12.5, fontStyle: FontStyle.italic))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => onAnswer(r, false), child: const Text('Tolak'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: () => onAnswer(r, true), child: const Text('Setujui'))),
          ]),
        ],
      ]),
    );
  }
}
