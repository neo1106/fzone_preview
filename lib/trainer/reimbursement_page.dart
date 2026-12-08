import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'document_widgets.dart';

const _base = '/staff/reimbursements';

/// Employee reimbursement: send an expense with a photo of the receipt, follow the approval.
class ReimbursementPage extends StatelessWidget {
  const ReimbursementPage({super.key});

  Future<void> _request(BuildContext context, List<String> categories, Future<void> Function() reload) async {
    final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _Form(categories));
    if (sent == true && context.mounted) {
      toast(context, 'Pengajuan reimburse terkirim dan menunggu persetujuan.');
      await reload();
    }
  }

  Future<void> _cancel(BuildContext context, Object? id, Future<void> Function() reload) async {
    if (!await confirm(context, 'Batalkan pengajuan?', 'Pengajuan dan foto buktinya akan dihapus.', action: 'Batalkan')) return;
    if (!context.mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('$_base/$id/cancel'), success: 'Pengajuan dibatalkan.');
    if (res != null) await reload();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Reimburse',
    body: AsyncBody<Map<String, dynamic>>(
      // The signed proof links change on every call, so refresh less often.
      interval: const Duration(minutes: 2),
      load: () async => asMap((await Session.instance.api.get(_base))['data']),
      builder: (context, d, reload) {
        final items = asList(d['requests']).map(asMap).toList();
        final categories = asList(d['categories']).map(str).toList();
        num total(String status) => items.where((r) => r['status'] == status).fold<num>(0, (s, r) => s + toNum(r['amount']));
        return pageList([
          HeroCard(
            colors: const [Color(0xFF0C4A6E), Color(0xFF0284C7), Color(0xFF2DD4BF)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const GlassPill('Reimburse', icon: Icons.receipt_long_rounded),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: StatBox('Menunggu', Fmt.rupiah(total('pending')))),
                const SizedBox(width: 10),
                Expanded(child: StatBox('Disetujui', Fmt.rupiah(total('approved')))),
              ]),
              const SizedBox(height: 10),
              const Text('Yang disetujui dibayar bersama gaji.', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _request(context, categories, reload),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajukan reimburse'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 54)),
          ),
          SectionTitle('Riwayat (${items.length})'),
          if (items.isEmpty) const Panel(child: EmptyBox('Belum ada pengajuan reimburse.', icon: Icons.receipt_long_outlined)),
          ResponsiveGrid(gap: 10, children: [for (final r in items) _card(context, r, reload)]),
        ]);
      },
    ),
  );

  Widget _card(BuildContext context, Map<String, dynamic> r, Future<void> Function() reload) {
    final hint = Theme.of(context).hintColor;
    final (label, color) = requestStatus(str(r['status']));
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Tag(label, color))),
          Text(Fmt.date(r['expense_date']), style: TextStyle(color: hint, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 10),
        Text(Fmt.rupiah(r['amount']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        Text('${str(r['category'])} • ${str(r['description'])}', style: TextStyle(color: hint, fontSize: 12.5)),
        if (str(r['pay_period']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Dibayar pada gaji ${Fmt.date(r['pay_period'], pattern: 'MMMM yyyy')}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
        if (str(r['note']).isNotEmpty) ...[const SizedBox(height: 8), NoticeBox('Catatan: ${str(r['note'])}', color, Icons.info_outline_rounded)],
        Row(children: [
          if (str(r['proof']).isNotEmpty) TextButton.icon(onPressed: () => openSigned(context, str(r['proof'])), icon: const Icon(Icons.image_outlined, size: 18), label: const Text('Lihat bukti')),
          const Spacer(),
          if (r['status'] == 'pending') TextButton(onPressed: () => _cancel(context, r['id'], reload), child: const Text('Batalkan')),
        ]),
      ]),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form(this.categories);
  final List<String> categories;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _category;
  Proof? _proof;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: now.subtract(const Duration(days: 365)), lastDate: now);
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.upload(
        _base,
        fields: {'expense_date': Fmt.ymd(_date), 'category': _category!, 'description': _description.text.trim(), 'amount': _amount.text},
        fileField: 'attachment',
        bytes: _proof!.bytes,
        filename: _proof!.name,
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

  @override
  Widget build(BuildContext context) {
    final ready = _category != null && _proof != null && (int.tryParse(_amount.text) ?? 0) > 0 && _description.text.trim().isNotEmpty;
    return RequestSheet(
      icon: Icons.receipt_long_rounded,
      title: 'Ajukan reimburse',
      subtitle: 'Sertakan foto struk atau nota',
      busy: _busy,
      error: _error,
      onSend: ready ? _send : null,
      children: [
        const FieldLabel('Kategori'),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final c in widget.categories) PickChip(c, selected: _category == c, onTap: () => setState(() => _category = c))]),
        const FieldLabel('Tanggal pengeluaran'),
        OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event_rounded), label: Text(Fmt.date(Fmt.ymd(_date)))),
        const FieldLabel('Nominal'),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          decoration: softInput('0', prefix: 'Rp '),
          onChanged: (_) => setState(() {}),
        ),
        const FieldLabel('Keterangan'),
        TextField(controller: _description, maxLength: 255, decoration: softInput('Untuk apa biayanya'), onChanged: (_) => setState(() {})),
        const FieldLabel('Foto bukti'),
        ProofField(value: _proof, onChanged: (p) => setState(() => _proof = p)),
      ],
    );
  }
}
