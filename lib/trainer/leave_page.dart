import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'document_widgets.dart';

const _base = '/staff/documents/leave';

String _num(dynamic v) {
  final n = toNum(v);
  return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
}

String _range(dynamic start, dynamic end) {
  final s = Fmt.parse(start);
  final e = Fmt.parse(end);
  if (s == null || e == null) return '-';
  if (DateUtils.isSameDay(s, e)) return Fmt.date(start);
  return '${Fmt.date(start, pattern: s.year == e.year ? 'd MMM' : 'd MMM yyyy')} – ${Fmt.date(end)}';
}

/// Trainer (employee) leave: balances, request form and history. Same visual language as the member leave page.
class TrainerLeavePage extends StatefulWidget {
  const TrainerLeavePage({super.key});

  @override
  State<TrainerLeavePage> createState() => _TrainerLeavePageState();
}

class _TrainerLeavePageState extends State<TrainerLeavePage> {
  String _filter = ''; // '' = all statuses

  Future<void> _request(List<Map<String, dynamic>> types, Future<void> Function() reload) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LeaveForm(types),
    );
    if (sent == true && mounted) {
      toast(context, 'Pengajuan terkirim dan menunggu persetujuan.');
      await reload();
    }
  }

  Future<void> _cancel(Map<String, dynamic> r, Future<void> Function() reload) async {
    if (!await confirm(context, 'Batalkan pengajuan?', 'Pengajuan ${str(r['type'])} (${_range(r['start_date'], r['end_date'])}) akan dibatalkan.', action: 'Batalkan')) return;
    if (!mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('$_base/${r['id']}/cancel'), success: 'Pengajuan dibatalkan.');
    if (res != null) await reload();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Cuti',
    body: AsyncBody<Map<String, dynamic>>(
      load: () async => asMap((await Session.instance.api.get(_base))['data']),
      builder: (context, d, reload) {
        final types = asList(d['types']).map(asMap).toList();
        final requests = asList(d['requests']).map(asMap).toList();
        final shown = requests.where((r) => _filter.isEmpty || r['status'] == _filter).toList();
        final annual = types.where((t) => t['quota_period'] == 'year' && t['quota_days'] != null).firstOrNull;

        return pageList([
          _Hero(annual: annual, requests: requests),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _request(types, reload),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajukan cuti / izin'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 54)),
          ),
          const SectionTitle('Jenis cuti & saldo'),
          _Balances(types),
          SectionTitle('Riwayat pengajuan (${requests.length})'),
          if (requests.isNotEmpty) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in const [('', 'Semua'), ('pending', 'Menunggu'), ('approved', 'Disetujui'), ('rejected', 'Ditolak'), ('cancelled', 'Dibatalkan')])
                PickChip(f.$2, selected: _filter == f.$1, onTap: () => setState(() => _filter = f.$1)),
            ]),
            const SizedBox(height: 12),
          ],
          if (shown.isEmpty)
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: EmptyBox(requests.isEmpty ? 'Belum ada pengajuan cuti.' : 'Tidak ada pengajuan dengan status ini.', icon: Icons.beach_access_outlined),
            )
          else
            ResponsiveGrid(gap: 10, children: [for (final r in shown) _LeaveCard(r, onCancel: () => _cancel(r, reload))]),
        ]);
      },
    ),
  );
}

// ------------------------------------------------------------------ overview

class _Hero extends StatelessWidget {
  const _Hero({required this.annual, required this.requests});
  final Map<String, dynamic>? annual;
  final List<Map<String, dynamic>> requests;

  @override
  Widget build(BuildContext context) {
    final a = annual;
    final eligible = a?['eligible'] == true;
    final quota = toNum(a?['quota_days']);
    final left = toNum(a?['remaining']);
    int count(String status) => requests.where((r) => r['status'] == status).length;

    return HeroCard(
      colors: const [Color(0xFF0C4A6E), Color(0xFF0284C7), Color(0xFF2DD4BF)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GlassPill('Tahun ${DateTime.now().year}', icon: Icons.event_rounded),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a == null ? 'Cuti & izin' : str(a['name']), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.3)),
              const SizedBox(height: 6),
              Text(
                a == null
                    ? 'Ajukan dan pantau status pengajuan Anda.'
                    : eligible
                        ? 'Terpakai ${_num(a['used'])} hari${toNum(a['pending']) > 0 ? ' • menunggu ${_num(a['pending'])} hari' : ''}'
                        : 'Belum berlaku: masa kerja minimum belum terpenuhi.',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.35),
              ),
            ]),
          ),
          if (a != null && eligible) ...[
            const SizedBox(width: 12),
            Ring(
              value: quota <= 0 ? 0 : (left / quota).clamp(0, 1).toDouble(),
              size: 92,
              stroke: 8,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_num(left), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1)),
                const Text('hari sisa', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: StatBox('Menunggu', count('pending'))),
          const SizedBox(width: 10),
          Expanded(child: StatBox('Disetujui', count('approved'))),
          const SizedBox(width: 10),
          Expanded(child: StatBox('Ditolak', count('rejected'))),
        ]),
      ]),
    );
  }
}

/// One row per leave type: what it is on the left, what is left of it on the right.
class _Balances extends StatelessWidget {
  const _Balances(this.types);
  final List<Map<String, dynamic>> types;

  static (String, Color) _value(Map<String, dynamic> t) {
    if (t['quota_period'] == 'year' && t['quota_days'] != null) {
      if (t['eligible'] != true) return ('Belum berlaku', Colors.blueGrey);
      return ('Sisa ${_num(t['remaining'])} hari', toNum(t['remaining']) > 0 ? emerald : rose);
    }
    if (t['quota_period'] == 'event' && t['quota_days'] != null) return ('Maks. ${_num(t['quota_days'])} hari', brand);
    return ('Tanpa batas', violet);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Column(children: [
        for (var i = 0; i < types.length; i++) ...[
          if (i > 0) Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: .6)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(children: [
              IconChip(types[i]['requires_attachment'] == true ? Icons.attach_file_rounded : Icons.event_available_rounded, color: _value(types[i]).$2, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(str(types[i]['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    [types[i]['is_paid'] == true ? 'Berbayar' : 'Tanpa gaji', if (types[i]['requires_attachment'] == true) 'wajib lampiran'].join(' • '),
                    style: TextStyle(color: hint, fontSize: 12),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Tag(_value(types[i]).$1, _value(types[i]).$2),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------------ history

class _LeaveCard extends StatelessWidget {
  const _LeaveCard(this.r, {required this.onCancel});
  final Map<String, dynamic> r;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final status = str(r['status']);
    final (label, color) = switch (status) {
      'pending' => ('Menunggu persetujuan', amber),
      'approved' => ('Disetujui', emerald),
      'rejected' => ('Ditolak', rose),
      'cancelled' => ('Dibatalkan', Colors.blueGrey),
      _ => (status, Colors.blueGrey),
    };
    final inactive = status == 'cancelled' || status == 'rejected';
    final reason = str(r['reason']);
    final note = str(r['note']);

    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Tag(label, color))),
          const SizedBox(width: 10),
          Text('${_num(r['days'])} hari', style: TextStyle(fontWeight: FontWeight.w900, color: inactive ? hint : null)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.beach_access_rounded, size: 20, color: inactive ? hint : brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _range(r['start_date'], r['end_date']),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: inactive ? hint : null, decoration: status == 'cancelled' ? TextDecoration.lineThrough : null),
            ),
          ),
        ]),
        Padding(padding: const EdgeInsets.only(top: 3, left: 28), child: Text(str(r['type'], '-'), style: TextStyle(color: hint, fontSize: 12.5))),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('“$reason”', style: TextStyle(color: hint, fontSize: 13, fontStyle: FontStyle.italic, height: 1.35)),
        ],
        if (note.isNotEmpty) ...[const SizedBox(height: 10), NoticeBox('Catatan: $note', color, Icons.info_outline_rounded)],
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

// ------------------------------------------------------------------ request form

class _LeaveForm extends StatefulWidget {
  const _LeaveForm(this.types);
  final List<Map<String, dynamic>> types;

  @override
  State<_LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<_LeaveForm> {
  final _reason = TextEditingController();
  int? _type;
  DateTimeRange? _picked;
  Proof? _proof;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, now.month - 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _picked,
      helpText: 'Pilih tanggal cuti',
      saveText: 'Pilih',
    );
    if (picked != null && mounted) {
      setState(() {
        _picked = picked;
        _error = null;
      });
    }
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.upload(
        _base,
        fields: {'leave_type_id': '$_type', 'start_date': Fmt.ymd(_picked!.start), 'end_date': Fmt.ymd(_picked!.end), 'reason': _reason.text.trim()},
        fileField: _proof == null ? null : 'attachment',
        bytes: _proof?.bytes,
        filename: _proof?.name,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 18),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
  );

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hint = Theme.of(context).hintColor;
    final types = widget.types;
    final needsProof = types.any((t) => toNum(t['id']).toInt() == _type && t['requires_attachment'] == true);
    final ready = _type != null && _picked != null && (!needsProof || _proof != null);
    final fill = brand.withValues(alpha: .05);

    Widget side(String label, DateTime? d) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hint)),
        const SizedBox(height: 2),
        Text(d == null ? 'Pilih' : Fmt.date(Fmt.ymd(d)), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: d == null ? hint : null)),
        if (d != null) Text(Fmt.date(Fmt.ymd(d), pattern: 'EEEE'), style: TextStyle(fontSize: 11.5, color: hint)),
      ]),
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92 - mq.viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
            child: Row(children: [
              const IconChip(Icons.beach_access_rounded, color: brand, size: 46, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Ajukan cuti / izin', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text('Perlu persetujuan atasan', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _label('Jenis cuti'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in types)
                    PickChip(str(t['name']), selected: _type == toNum(t['id']).toInt(), onTap: () => setState(() {
                      _type = toNum(t['id']).toInt();
                      _error = null;
                    })),
                ]),
                _label('Tanggal cuti'),
                Material(
                  color: brand.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _pickDates,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      child: Row(children: [
                        const Icon(Icons.date_range_rounded, color: brand),
                        const SizedBox(width: 12),
                        side('Mulai', _picked?.start),
                        Icon(Icons.arrow_forward_rounded, size: 18, color: hint),
                        const SizedBox(width: 12),
                        side('Selesai', _picked?.end),
                        Icon(Icons.chevron_right_rounded, color: hint),
                      ]),
                    ),
                  ),
                ),
                _label('Alasan (opsional)'),
                TextField(
                  controller: _reason,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: 'Ceritakan singkat alasan cuti', counterText: '', isDense: true, filled: true, fillColor: fill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
                ),
                _label(needsProof ? 'Lampiran (wajib, mis. surat dokter)' : 'Lampiran (opsional)'),
                ProofField(value: _proof, onChanged: (p) => setState(() => _proof = p)),
                if (_error != null) ...[const SizedBox(height: 12), NoticeBox(_error!, rose, Icons.error_outline_rounded)],
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ready && !_busy ? _send : null,
                icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 19),
                label: Text(ready ? 'Kirim pengajuan' : 'Pilih jenis dan tanggal'),
                style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
