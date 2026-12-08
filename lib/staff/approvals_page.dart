import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../trainer/document_widgets.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';

const _labels = {'leave': 'Cuti', 'overtime': 'Lembur', 'loan': 'Kasbon', 'reimburse': 'Reimburse'};
const _icons = {'leave': Icons.beach_access_rounded, 'overtime': Icons.more_time_rounded, 'loan': Icons.account_balance_wallet_rounded, 'reimburse': Icons.request_quote_rounded};

/// Requests waiting for a decision (leave, overtime, cash advance), limited to what the account may approve.
class ApprovalsPage extends StatefulWidget {
  const ApprovalsPage({super.key});

  @override
  State<ApprovalsPage> createState() => _ApprovalsPageState();
}

class _ApprovalsPageState extends State<ApprovalsPage> {
  String _filter = '';

  Future<void> _decide(Map<String, dynamic> item, bool approve, Future<void> Function() reload) async {
    final note = await showDialog<String>(context: context, builder: (_) => _DecisionDialog(item: item, approve: approve));
    if (note == null || !mounted) return;
    final res = await runAction(
      context,
      () => Session.instance.api.post('/staff/approvals/${item['type']}/${item['id']}', body: {'action': approve ? 'approve' : 'reject', 'note': note}),
      success: approve ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
    );
    if (res != null) await reload();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Persetujuan',
    body: AsyncBody<Map<String, dynamic>>(
      interval: const Duration(seconds: 60),
      load: () async => asMap((await Session.instance.api.get('/staff/approvals'))['data']),
      builder: (context, d, reload) {
        final types = asList(d['types']).map(str).toList();
        final items = asList(d['items']).map(asMap).toList();
        final shown = items.where((i) => _filter.isEmpty || i['type'] == _filter).toList();

        return pageList([
          Wrap(spacing: 8, runSpacing: 8, children: [
            PickChip('Semua (${items.length})', selected: _filter.isEmpty, onTap: () => setState(() => _filter = '')),
            for (final t in types)
              PickChip('${_labels[t] ?? t} (${items.where((i) => i['type'] == t).length})', selected: _filter == t, onTap: () => setState(() => _filter = t)),
          ]),
          const SizedBox(height: 14),
          if (shown.isEmpty)
            const Panel(child: EmptyBox('Tidak ada pengajuan yang menunggu.', icon: Icons.task_alt_rounded))
          else
            ResponsiveGrid(gap: 10, children: [for (final i in shown) _card(context, i, reload)]),
        ]);
      },
    ),
  );

  Widget _card(BuildContext context, Map<String, dynamic> i, Future<void> Function() reload) {
    final hint = Theme.of(context).hintColor;
    final note = str(i['note']);
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Avatar(name: str(i['staff'], '?'), photo: i['photo'], size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(i['staff'], '-'), style: const TextStyle(fontWeight: FontWeight.w900)),
              Text([str(i['position']), Fmt.date(i['created_at'], pattern: 'd MMM')].where((e) => e.isNotEmpty).join(' • '), style: TextStyle(color: hint, fontSize: 12)),
            ]),
          ),
          Tag(_labels[i['type']] ?? str(i['type']), amber),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(_icons[i['type']] ?? Icons.description_rounded, size: 20, color: brand),
          const SizedBox(width: 8),
          Expanded(child: Text(str(i['title']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
        ]),
        for (final line in asList(i['lines'])) Padding(padding: const EdgeInsets.only(top: 3, left: 28), child: Text(str(line), style: TextStyle(color: hint, fontSize: 12.5))),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('“$note”', style: TextStyle(color: hint, fontSize: 13, fontStyle: FontStyle.italic))),
        if (str(i['proof']).isNotEmpty)
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => openSigned(context, str(i['proof'])), icon: const Icon(Icons.image_outlined, size: 18), label: const Text('Lihat bukti'))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => _decide(i, false, reload),
              style: OutlinedButton.styleFrom(foregroundColor: rose, side: BorderSide(color: rose.withValues(alpha: .45)), minimumSize: const Size(0, 44)),
              child: const Text('Tolak'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: () => _decide(i, true, reload),
              style: FilledButton.styleFrom(backgroundColor: emerald, foregroundColor: Colors.white, minimumSize: const Size(0, 44)),
              child: const Text('Setujui'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Confirms a decision; rejecting leave or overtime needs a reason. Pops the note, or null when cancelled.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.item, required this.approve});
  final Map<String, dynamic> item;
  final bool approve;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _note = TextEditingController();

  /// Rejections of leave and overtime need a reason; so does approving overtime that was only detected from a scan.
  bool get _needsNote => widget.approve ? widget.item['needs_note'] == true : (widget.item['type'] == 'leave' || widget.item['type'] == 'overtime');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.approve ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
    content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${str(widget.item['staff'])} • ${str(widget.item['title'])}'),
      const SizedBox(height: 10),
      TextField(
        controller: _note,
        maxLength: 255,
        decoration: InputDecoration(labelText: _needsNote ? (widget.approve ? 'Alasan persetujuan (tanpa pengajuan)' : 'Alasan penolakan') : 'Catatan (opsional)'),
        onChanged: (_) => setState(() {}),
      ),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
      FilledButton(
        onPressed: _needsNote && _note.text.trim().isEmpty ? null : () => Navigator.pop(context, _note.text.trim()),
        child: Text(widget.approve ? 'Setujui' : 'Tolak'),
      ),
    ],
  );
}
