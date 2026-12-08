import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'document_widgets.dart';

const _base = '/staff/overtime';

/// Employee overtime: request, follow the approval, history.
class OvertimePage extends StatelessWidget {
  const OvertimePage({super.key});

  Future<void> _request(BuildContext context, Future<void> Function() reload) async {
    final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _Form());
    if (sent == true && context.mounted) {
      toast(context, 'Pengajuan lembur terkirim dan menunggu persetujuan.');
      await reload();
    }
  }

  Future<void> _cancel(BuildContext context, Object? id, Future<void> Function() reload) async {
    if (!await confirm(context, 'Batalkan pengajuan?', 'Pengajuan lembur ini akan dibatalkan.', action: 'Batalkan')) return;
    if (!context.mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('$_base/$id/cancel'), success: 'Pengajuan dibatalkan.');
    if (res != null) await reload();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Lembur',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: () async => asList(asMap((await Session.instance.api.get(_base))['data'])['requests']).map(asMap).toList(),
      builder: (context, items, reload) {
        final month = Fmt.ymd(DateTime.now()).substring(0, 7);
        final approved = items.where((r) => r['status'] == 'approved' && str(r['work_date']).startsWith(month)).fold<num>(0, (s, r) => s + toNum(r['hours']));
        int count(String status) => items.where((r) => r['status'] == status).length;
        return pageList([
          HeroCard(
            colors: const [Color(0xFF0C4A6E), Color(0xFF0284C7), Color(0xFF2DD4BF)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const GlassPill('Lembur bulan ini', icon: Icons.more_time_rounded),
              const SizedBox(height: 14),
              Text('${_n(approved)} jam disetujui', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -.8)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: StatBox('Menunggu', count('pending'))),
                const SizedBox(width: 10),
                Expanded(child: StatBox('Disetujui', count('approved'))),
                const SizedBox(width: 10),
                Expanded(child: StatBox('Ditolak', count('rejected'))),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _request(context, reload),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajukan lembur'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 54)),
          ),
          SectionTitle('Riwayat (${items.length})'),
          if (items.isEmpty) const Panel(child: EmptyBox('Belum ada pengajuan lembur.', icon: Icons.more_time_rounded)),
          ResponsiveGrid(gap: 10, children: [for (final r in items) _card(context, r, reload)]),
        ]);
      },
    ),
  );

  static String _n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  Widget _card(BuildContext context, Map<String, dynamic> r, Future<void> Function() reload) {
    final hint = Theme.of(context).hintColor;
    final (label, color) = requestStatus(str(r['status']));
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Tag(label, color))),
          Text('${_n(toNum(r['hours']))} jam', style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 10),
        Text(Fmt.date(r['work_date'], pattern: 'EEEE, d MMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        Text('${str(r['start_time'])} – ${str(r['end_time'])} • ${r['day_type'] == 'offday' ? 'Hari libur' : 'Hari kerja'}', style: TextStyle(color: hint, fontSize: 12.5)),
        if (str(r['reason']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('“${str(r['reason'])}”', style: TextStyle(color: hint, fontSize: 13, fontStyle: FontStyle.italic))),
        if (str(r['note']).isNotEmpty) ...[const SizedBox(height: 8), NoticeBox('Catatan: ${str(r['note'])}', color, Icons.info_outline_rounded)],
        if (r['status'] == 'pending') Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _cancel(context, r['id'], reload), child: const Text('Batalkan'))),
      ]),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _reason = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _consent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static String _hm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: now.subtract(const Duration(days: 31)), lastDate: now.add(const Duration(days: 60)));
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _start : _end) ?? TimeOfDay(hour: start ? 17 : 19, minute: 0));
    if (t != null && mounted) {
      setState(() {
        start ? _start = t : _end = t;
        _error = null;
      });
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.post(_base, body: {'work_date': Fmt.ymd(_date), 'start_time': _hm(_start!), 'end_time': _hm(_end!), 'reason': _reason.text.trim(), 'consent': _consent});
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

  @override
  Widget build(BuildContext context) {
    final ready = _start != null && _end != null && _consent && _reason.text.trim().isNotEmpty;
    return RequestSheet(
      icon: Icons.more_time_rounded,
      title: 'Ajukan lembur',
      subtitle: 'Perlu persetujuan atasan',
      busy: _busy,
      error: _error,
      onSend: ready ? _send : null,
      children: [
        const FieldLabel('Tanggal'),
        OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event_rounded), label: Text(Fmt.date(Fmt.ymd(_date), pattern: 'EEEE, d MMM yyyy'))),
        const FieldLabel('Jam'),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _pickTime(true), child: Text(_start == null ? 'Mulai' : _hm(_start!)))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () => _pickTime(false), child: Text(_end == null ? 'Selesai' : _hm(_end!)))),
        ]),
        const FieldLabel('Pekerjaan / alasan'),
        TextField(controller: _reason, minLines: 2, maxLines: 4, maxLength: 1000, decoration: softInput('Apa yang dikerjakan'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _consent,
          onChanged: (v) => setState(() => _consent = v == true),
          title: const Text('Saya bersedia bekerja lembur pada waktu tersebut.', style: TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}
