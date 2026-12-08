import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'buy_page.dart';

/// Member: membership leave (cuti). See the leave allowance and rules, request a leave and follow its status.
class LeavePage extends StatefulWidget {
  const LeavePage({super.key});

  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  int _version = 0;

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    // Each call may fail on its own (e.g. 404 without an active membership) without hiding the rest.
    Future<Map<String, dynamic>> safe(Future<Map<String, dynamic>> f) => f.catchError((_) => <String, dynamic>{});
    final r = await Future.wait([
      safe(api.get('/member/leaves/subscription')),
      safe(api.get('/member/leaves/summary')),
      safe(api.get('/member/leaves/settings')),
      safe(api.get('/member/leaves', query: {'per_page': 50})),
    ]);
    final sub = asMap(r[0]['data']);
    final settings = asMap(r[2]['data']);
    return {
      'sub': asMap(sub['subscription']),
      'info': asMap(sub['leave_info']).isNotEmpty ? asMap(sub['leave_info']) : settings,
      'settings': settings,
      'summary': asMap(r[1]['data']),
      'leaves': asList(asMap(r[3]['data'])['data']).map(asMap).toList(),
    };
  }

  Future<void> _request(Map<String, dynamic> sub, Map<String, dynamic> info) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => LeaveRequestSheet(subscription: sub, info: info),
    );
    if (sent == true && mounted) setState(() => _version++);
  }

  Future<void> _cancel(Map<String, dynamic> leave) async {
    if (!await confirm(context, 'Batalkan pengajuan?', 'Pengajuan cuti ${_range(leave)} akan dibatalkan.', action: 'Batalkan')) return;
    if (!mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('/member/leaves/${leave['id']}/cancel'), success: 'Pengajuan cuti dibatalkan.');
    if (res != null && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Cuti Membership',
    body: AsyncBody<Map<String, dynamic>>(
      key: ValueKey(_version),
      load: _load,
      builder: (context, d, reload) {
        final sub = asMap(d['sub']);
        final info = asMap(d['info']);
        final settings = asMap(d['settings']);
        final summary = asMap(d['summary']);
        final leaves = (d['leaves'] as List).cast<Map<String, dynamic>>();
        final hasMembership = sub.isNotEmpty;

        return pageList([
          _LeaveHero(sub: sub, info: info, summary: summary, onBuy: () => openBuyPage(context, tab: 0)),
          const SizedBox(height: 14),
          if (hasMembership)
            FilledButton.icon(
              onPressed: () => _request(sub, info),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajukan cuti'),
              style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 54)),
            ),
          const SectionTitle('Ketentuan cuti'),
          _Rules(settings: settings.isNotEmpty ? settings : info),
          SectionTitle('Riwayat pengajuan (${leaves.length})'),
          if (leaves.isEmpty)
            const Panel(padding: EdgeInsets.symmetric(vertical: 14), child: EmptyBox('Belum ada pengajuan cuti.', icon: Icons.beach_access_outlined))
          else
            for (final l in leaves) Padding(padding: const EdgeInsets.only(bottom: 10), child: _LeaveCard(l, onCancel: () => _cancel(l))),
        ]);
      },
    ),
  );
}

// ---------------------------------------------------------------------------------------------- helpers

String _date(dynamic v, {String pattern = 'd MMM yyyy'}) => Fmt.date(v, pattern: pattern);

String _range(Map<String, dynamic> l) {
  final s = Fmt.parse(l['start_date']);
  final e = Fmt.parse(l['end_date']);
  if (s == null || e == null) return '';
  final sameYear = s.year == e.year;
  final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
  if (sameDay) return _date(l['end_date']);
  return '${_date(l['start_date'], pattern: sameYear ? 'd MMM' : 'd MMM yyyy')} – ${_date(l['end_date'])}';
}

String _fee(num v) => Fmt.rupiah(v);

// ---------------------------------------------------------------------------------------------- page parts

class _LeaveHero extends StatelessWidget {
  const _LeaveHero({required this.sub, required this.info, required this.summary, required this.onBuy});
  final Map<String, dynamic> sub;
  final Map<String, dynamic> info;
  final Map<String, dynamic> summary;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    if (sub.isEmpty) {
      return HeroCard(
        colors: const [Color(0xFF0F172A), Color(0xFF334155), Color(0xFF64748B)],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const GlassPill('Cuti membership', icon: Icons.beach_access_rounded),
          const SizedBox(height: 14),
          const Text('Belum ada membership aktif', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.15, letterSpacing: -.3)),
          const SizedBox(height: 6),
          const Text('Cuti hanya bisa diajukan untuk membership yang sedang aktif.', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 13, height: 1.35)),
          const SizedBox(height: 14),
          GlassButton(label: 'Lihat paket', icon: Icons.arrow_forward_rounded, onTap: onBuy, solid: true),
        ]),
      );
    }

    final paid = info['is_paid'] == true || info['is_paid'] == 1;
    final freeTotal = toNum(info['free_days_per_year']).toInt();
    final freeLeft = toNum(info['remaining_free_days']).toInt();
    final pending = toNum(summary['pending']).toInt();
    final approved = toNum(summary['approved']).toInt();
    final done = toNum(summary['completed']).toInt();

    return HeroCard(
      colors: const [Color(0xFF0C4A6E), Color(0xFF0284C7), Color(0xFF2DD4BF)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          const GlassPill('Membership aktif', icon: Icons.verified_rounded),
          GlassPill('s.d. ${_date(sub['end_date'])}', icon: Icons.event_rounded),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(sub, ['membership_name'], 'Membership'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.3)),
              const SizedBox(height: 6),
              Text(
                !paid
                    ? 'Cuti tanpa biaya'
                    : freeTotal > 0
                        ? 'Jatah cuti gratis $freeTotal hari / tahun'
                        : 'Cuti dikenakan biaya',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ]),
          ),
          if (paid && freeTotal > 0) ...[
            const SizedBox(width: 12),
            Ring(
              value: freeTotal == 0 ? 0 : freeLeft / freeTotal,
              size: 86,
              stroke: 8,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$freeLeft', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, height: 1)),
                const Text('hari gratis', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Box('Menunggu', '$pending')),
          const SizedBox(width: 10),
          Expanded(child: _Box('Disetujui', '$approved')),
          const SizedBox(width: 10),
          Expanded(child: _Box('Selesai', '$done')),
        ]),
      ]),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
    ]),
  );
}

/// What the gym allows: duration, price and notice period.
class _Rules extends StatelessWidget {
  const _Rules({required this.settings});
  final Map<String, dynamic> settings;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final paid = settings['is_paid'] == true || settings['is_paid'] == 1;
    final minDays = math.max(1, toNum(settings['min_days']).toInt());
    final maxDays = toNum(settings['max_days']).toInt();
    final advance = toNum(settings['min_advance_days']).toInt();
    final free = toNum(settings['free_days_per_year']).toInt();
    final flat = str(settings['pricing_type']) == 'flat';
    final notes = str(settings['notes']);

    String price() {
      if (!paid) return 'Gratis, tanpa biaya.';
      final base = flat ? '${_fee(toNum(settings['flat_fee']))} per pengajuan' : '${_fee(toNum(settings['daily_fee']))} per hari';
      return free > 0 ? '$base. Gratis $free hari pertama tiap tahun.' : '$base.';
    }

    final rows = <(IconData, String, String)>[
      (Icons.date_range_rounded, 'Lama cuti', maxDays > 0 ? '$minDays–$maxDays hari per pengajuan.' : 'Minimal $minDays hari per pengajuan.'),
      (Icons.payments_rounded, 'Biaya', price()),
      if (advance > 0) (Icons.notifications_active_rounded, 'Waktu pengajuan', 'Ajukan minimal $advance hari sebelum cuti dimulai.'),
      (Icons.event_available_rounded, 'Masa berlaku', 'Setelah cuti selesai, masa berlaku membership diperpanjang sesuai lama cuti.'),
      (Icons.how_to_reg_rounded, 'Persetujuan', 'Pengajuan perlu disetujui petugas gym. Selama menunggu, kamu masih bisa membatalkannya.'),
      if (notes.isNotEmpty) (Icons.sticky_note_2_rounded, 'Catatan gym', notes),
    ];

    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: .6)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(height: 32, width: 32, decoration: BoxDecoration(color: brand.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)), child: Icon(rows[i].$1, size: 17, color: brand)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(rows[i].$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(rows[i].$3, style: TextStyle(color: hint, fontSize: 12.5, height: 1.35)),
                ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _LeaveCard extends StatelessWidget {
  const _LeaveCard(this.l, {required this.onCancel});
  final Map<String, dynamic> l;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final status = str(l['status']);
    final start = Fmt.parse(l['start_date']);
    final end = Fmt.parse(l['end_date']);
    final today = DateUtils.dateOnly(DateTime.now());
    final running = status == 'approved' && start != null && end != null && !today.isBefore(DateUtils.dateOnly(start)) && !today.isAfter(DateUtils.dateOnly(end));

    final (label, color) = running
        ? ('Sedang cuti', violet)
        : switch (status) {
            'pending' => ('Menunggu persetujuan', amber),
            'approved' => ('Disetujui', emerald),
            'rejected' => ('Ditolak', rose),
            'cancelled' => ('Dibatalkan', Colors.blueGrey),
            'completed' => ('Selesai', brand),
            _ => (status.isEmpty ? '-' : status, Colors.blueGrey),
          };

    final days = toNum(l['total_days']).toInt();
    final fee = toNum(l['fee_amount']);
    final payment = str(l['payment_status']);
    final reason = str(l['reason']);
    final rejection = str(l['rejection_reason']);
    final inactive = status == 'cancelled' || status == 'rejected';

    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11.5)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text('$days hari', style: TextStyle(fontWeight: FontWeight.w900, color: inactive ? hint : null)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.beach_access_rounded, size: 20, color: inactive ? hint : brand),
          const SizedBox(width: 8),
          Expanded(child: Text(_range(l), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: inactive ? hint : null, decoration: status == 'cancelled' ? TextDecoration.lineThrough : null))),
        ]),
        if (pick(asMap(asMap(l['subscription'])['membership']), ['name']).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 3, left: 28), child: Text(pick(asMap(asMap(l['subscription'])['membership']), ['name']), style: TextStyle(color: hint, fontSize: 12.5))),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('“$reason”', style: TextStyle(color: hint, fontSize: 13, fontStyle: FontStyle.italic, height: 1.35)),
        ],
        if (status == 'rejected' && rejection.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: rose.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 17, color: rose),
              const SizedBox(width: 8),
              Expanded(child: Text('Alasan penolakan: $rejection', style: const TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600))),
            ]),
          ),
        ],
        if (!inactive) ...[
          const SizedBox(height: 10),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
            Icon(Icons.payments_outlined, size: 16, color: hint),
            if (fee <= 0)
              Text('Gratis', style: TextStyle(color: emerald.withValues(alpha: .95), fontWeight: FontWeight.w800, fontSize: 12.5))
            else ...[
              Text(status == 'pending' ? 'Biaya ${_fee(fee)}' : _fee(fee), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
              _Mini(payment == 'paid' ? 'Lunas' : (payment == 'waived' ? 'Dibebaskan' : 'Belum dibayar'), payment == 'paid' || payment == 'waived' ? emerald : amber),
            ],
          ]),
        ],
        if (status == 'pending') ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded, size: 18),
            label: const Text('Batalkan pengajuan'),
            style: OutlinedButton.styleFrom(foregroundColor: rose, side: BorderSide(color: rose.withValues(alpha: .45)), minimumSize: const Size(double.infinity, 44)),
          ),
        ],
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
  );
}

// ---------------------------------------------------------------------------------------------- request sheet

/// Form to request a leave: pick the dates (or a quick duration), see the cost, add a reason, send.
/// Pops `true` once the request is sent.
class LeaveRequestSheet extends StatefulWidget {
  const LeaveRequestSheet({super.key, required this.subscription, required this.info, @visibleForTesting this.initialRange});
  final Map<String, dynamic> subscription;
  final Map<String, dynamic> info;

  /// For previews and tests: open with these dates already chosen.
  final DateTimeRange? initialRange;

  @override
  State<LeaveRequestSheet> createState() => _LeaveRequestSheetState();
}

class _LeaveRequestSheetState extends State<LeaveRequestSheet> {
  static const _reasons = ['Sakit', 'Perjalanan', 'Liburan', 'Keperluan keluarga', 'Pekerjaan'];
  static const _quick = [3, 7, 14, 30];

  final _reason = TextEditingController();
  DateTimeRange? _range;
  Map<String, dynamic>? _fee;
  bool _feeLoading = false;
  int _feeRequest = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.initialRange;
    if (r != null) {
      _range = DateTimeRange(start: DateUtils.dateOnly(r.start), end: DateUtils.dateOnly(r.end));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _valid) _loadFee(_days!);
      });
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ rules

  DateTime get _today => DateUtils.dateOnly(DateTime.now());
  DateTime get _subStart => DateUtils.dateOnly(Fmt.parse(widget.subscription['start_date']) ?? _today);
  DateTime get _subEnd => DateUtils.dateOnly(Fmt.parse(widget.subscription['end_date']) ?? _today);
  int get _advance => toNum(widget.info['min_advance_days']).toInt();
  int get _min => math.max(1, toNum(widget.info['min_days']).toInt());
  int get _max => toNum(widget.info['max_days']).toInt() > 0 ? toNum(widget.info['max_days']).toInt() : 365;
  bool get _paid => widget.info['is_paid'] == true || widget.info['is_paid'] == 1;

  DateTime get _earliest {
    final e = _today.add(Duration(days: _advance));
    return e.isBefore(_subStart) ? _subStart : e;
  }

  int? get _days => _range == null ? null : _range!.end.difference(_range!.start).inDays + 1;

  String? get _problem {
    final r = _range;
    final d = _days;
    if (r == null || d == null) return null;
    if (d < _min) return 'Lama cuti minimal $_min hari.';
    if (d > _max) return 'Lama cuti maksimal $_max hari.';
    if (r.start.isBefore(_earliest)) return _advance > 0 ? 'Cuti dimulai paling cepat ${_date(_earliest.toIso8601String())} (ajukan minimal $_advance hari sebelumnya).' : 'Cuti tidak bisa dimulai sebelum hari ini.';
    if (r.end.isAfter(_subEnd)) return 'Cuti harus berada dalam masa berlaku membership (s.d. ${_date(_subEnd.toIso8601String())}).';
    return null;
  }

  bool get _valid => _range != null && _problem == null;

  // ------------------------------------------------------------------ actions

  void _setRange(DateTimeRange r) {
    setState(() {
      _range = r;
      _error = null;
      _fee = null;
    });
    if (_valid) _loadFee(_days!);
  }

  Future<void> _pickDates() async {
    if (_earliest.isAfter(_subEnd)) return;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: _earliest,
      lastDate: _subEnd,
      initialDateRange: _range != null && !_range!.start.isBefore(_earliest) && !_range!.end.isAfter(_subEnd) ? _range : null,
      helpText: 'Pilih tanggal cuti',
      saveText: 'Pilih',
    );
    if (picked != null && mounted) _setRange(DateTimeRange(start: DateUtils.dateOnly(picked.start), end: DateUtils.dateOnly(picked.end)));
  }

  void _quickPick(int days) {
    final start = _range != null && !_range!.start.isBefore(_earliest) ? _range!.start : _earliest;
    _setRange(DateTimeRange(start: start, end: start.add(Duration(days: days - 1))));
  }

  Future<void> _loadFee(int days) async {
    final id = ++_feeRequest;
    setState(() => _feeLoading = true);
    try {
      final res = await Session.instance.api.post('/member/leaves/calculate-fee', body: {'total_days': days});
      if (mounted && id == _feeRequest) setState(() => _fee = asMap(res['data']));
    } catch (_) {
      if (mounted && id == _feeRequest) setState(() => _fee = null);
    } finally {
      if (mounted && id == _feeRequest) setState(() => _feeLoading = false);
    }
  }

  Future<void> _submit() async {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await Session.instance.api.post('/member/leaves', body: {
        'start_date': Fmt.ymd(_range!.start),
        'end_date': Fmt.ymd(_range!.end),
        if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
      });
      if (!mounted) return;
      toast(context, str(res['message']).isNotEmpty ? str(res['message']) : 'Pengajuan cuti terkirim.');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      // The server explains rule violations in `errors` (e.g. {duration: "Durasi cuti maksimal 30 hari."}).
      final errs = e.body?['errors'];
      final detail = errs is Map && errs.isNotEmpty ? errs.values.map((v) => v is List && v.isNotEmpty ? '${v.first}' : '$v').join('\n') : e.message;
      setState(() {
        _busy = false;
        _error = detail;
      });
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hint = Theme.of(context).hintColor;
    final canPick = !_earliest.isAfter(_subEnd);
    final days = _days;
    final problem = _problem;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92 - mq.viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 10),
            child: Row(children: [
              const IconChip(Icons.beach_access_rounded, color: brand, size: 46, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Ajukan cuti', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text('${pick(widget.subscription, ['membership_name'], 'Membership')} • s.d. ${_date(widget.subscription['end_date'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const _Label('Tanggal cuti'),
                _DateTile(range: _range, enabled: canPick, onTap: _pickDates),
                if (!canPick)
                  const Padding(padding: EdgeInsets.only(top: 8), child: Text('Sisa masa berlaku membership terlalu singkat untuk mengajukan cuti.', style: TextStyle(color: rose, fontSize: 12.5, fontWeight: FontWeight.w700))),
                if (canPick) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in _quick)
                      if (q >= _min && q <= _max)
                        ChoiceChip(
                          label: Text('$q hari'),
                          selected: days == q,
                          showCheckmark: false,
                          onSelected: _earliest.add(Duration(days: q - 1)).isAfter(_subEnd) ? null : (_) => _quickPick(q),
                          backgroundColor: brand.withValues(alpha: .07),
                          selectedColor: brand,
                          labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: days == q ? Colors.white : null),
                        ),
                  ]),
                ],
                if (problem != null) ...[
                  const SizedBox(height: 10),
                  _Notice(problem, rose, Icons.error_outline_rounded),
                ],
                if (_valid) ...[
                  const SizedBox(height: 16),
                  _Summary(range: _range!, days: days!, paid: _paid, fee: _fee, loading: _feeLoading),
                ],
                const SizedBox(height: 18),
                const _Label('Alasan (opsional)'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in _reasons)
                    ChoiceChip(
                      label: Text(r),
                      selected: _reason.text == r,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _reason.text = _reason.text == r ? '' : r),
                      backgroundColor: brand.withValues(alpha: .07),
                      selectedColor: brand,
                      labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _reason.text == r ? Colors.white : null),
                    ),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: _reason,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 1000,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: 'Ceritakan singkat alasan cuti', counterText: '', isDense: true, filled: true, fillColor: brand.withValues(alpha: .05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _Notice(_error!, rose, Icons.error_outline_rounded),
                ],
              ]),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
            decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .5)))),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _valid && !_busy ? _submit : null,
                icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 19),
                label: Text(_valid ? 'Kirim pengajuan • $days hari' : 'Pilih tanggal cuti'),
                style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, this.color, this.icon);
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w700))),
    ]),
  );
}

/// Start → end date display that opens the range picker.
class _DateTile extends StatelessWidget {
  const _DateTile({required this.range, required this.enabled, required this.onTap});
  final DateTimeRange? range;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    Widget side(String label, DateTime? d) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hint)),
        const SizedBox(height: 2),
        Text(d == null ? 'Pilih' : _date(d.toIso8601String()), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: d == null ? hint : null)),
        if (d != null) Text(_date(d.toIso8601String(), pattern: 'EEEE'), style: TextStyle(fontSize: 11.5, color: hint)),
      ]),
    );
    return Material(
      color: brand.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            const Icon(Icons.date_range_rounded, color: brand),
            const SizedBox(width: 12),
            side('Mulai', range?.start),
            Icon(Icons.arrow_forward_rounded, size: 18, color: hint),
            const SizedBox(width: 12),
            side('Selesai', range?.end),
            Icon(Icons.chevron_right_rounded, color: hint),
          ]),
        ),
      ),
    );
  }
}

/// Duration, the part of it covered by the yearly free days, and the total cost.
class _Summary extends StatelessWidget {
  const _Summary({required this.range, required this.days, required this.paid, required this.fee, required this.loading});
  final DateTimeRange range;
  final int days;
  final bool paid;
  final Map<String, dynamic>? fee;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final total = toNum(fee?['fee']);
    final freeUsed = toNum(fee?['free_days_used']).toInt();
    final charged = toNum(fee?['chargeable_days']).toInt();
    final freeYear = toNum(fee?['free_days_per_year']).toInt();

    Widget row(String label, String value, {bool bold = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(color: hint, fontSize: 13, fontWeight: FontWeight.w600))),
        Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w800, fontSize: bold ? 17 : 13.5, color: color)),
      ]),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: emerald.withValues(alpha: .07), borderRadius: BorderRadius.circular(18), border: Border.all(color: emerald.withValues(alpha: .3))),
      child: Column(children: [
        row('Lama cuti', '$days hari'),
        if (paid) ...[
          if (loading && fee == null)
            const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (fee != null) ...[
            if (freeYear > 0) row('Memakai jatah gratis', '$freeUsed hari'),
            row('Dikenakan biaya', '$charged hari'),
            const Divider(height: 18),
            row('Total biaya', total > 0 ? _fee(total) : 'Gratis', bold: true, color: total > 0 ? null : emerald),
          ],
        ] else ...[
          const Divider(height: 18),
          row('Total biaya', 'Gratis', bold: true, color: emerald),
        ],
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 15, color: hint),
          const SizedBox(width: 6),
          Expanded(child: Text('Perlu persetujuan petugas gym. Setelah cuti selesai, masa berlaku membership diperpanjang $days hari.', style: TextStyle(color: hint, fontSize: 12, height: 1.35))),
        ]),
      ]),
    );
  }
}
