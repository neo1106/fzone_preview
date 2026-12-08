import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'document_widgets.dart';

const _base = '/staff/documents/loans';

(String, Color) _status(String status) => switch (status) {
  'pending' => ('Menunggu persetujuan', amber),
  'active' => ('Berjalan', brand),
  'paid' => ('Lunas', emerald),
  'rejected' => ('Ditolak', rose),
  'withdrawn' => ('Dibatalkan', Colors.blueGrey),
  'cancelled' => ('Dihentikan', Colors.blueGrey),
  _ => (status, Colors.blueGrey),
};

String _month(dynamic v) => Fmt.date(v, pattern: 'MMMM yyyy');

Widget _row(BuildContext context, String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(children: [
    Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Theme.of(context).hintColor))),
    Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
  ]),
);

/// Employee cash advances: request, follow the approval and the payroll deductions. Mirrors the leave page.
class TrainerLoanPage extends StatefulWidget {
  const TrainerLoanPage({super.key});

  @override
  State<TrainerLoanPage> createState() => _TrainerLoanPageState();
}

class _TrainerLoanPageState extends State<TrainerLoanPage> {
  String _filter = ''; // '' = all statuses

  Future<void> _request(Map<String, dynamic> policy, Future<void> Function() reload) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LoanForm(policy),
    );
    if (sent == true && mounted) {
      toast(context, 'Pengajuan kasbon terkirim dan menunggu persetujuan.');
      await reload();
    }
  }

  Future<void> _cancel(Map<String, dynamic> l, Future<void> Function() reload) async {
    if (!await confirm(context, 'Batalkan pengajuan?', 'Pengajuan kasbon ${Fmt.rupiah(l['amount'])} akan dibatalkan.', action: 'Batalkan')) return;
    if (!mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('$_base/${l['id']}/cancel'), success: 'Pengajuan dibatalkan.');
    if (res != null) await reload();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Kasbon',
    body: AsyncBody<Map<String, dynamic>>(
      load: () async => asMap((await Session.instance.api.get(_base))['data']),
      builder: (context, data, reload) {
        final loans = asList(data['loans']).map(asMap).toList();
        final policy = asMap(data['policy']);
        final blocked = str(policy['blocked']);
        final shown = loans.where((l) => _filter.isEmpty || l['status'] == _filter).toList();
        final waiting = loans.any((l) => l['status'] == 'pending');

        return pageList([
          _Hero(loans, policy),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: waiting || blocked.isNotEmpty ? null : () => _request(policy, reload),
            icon: Icon(waiting ? Icons.hourglass_top_rounded : Icons.add_rounded),
            label: Text(waiting ? 'Menunggu persetujuan' : 'Ajukan kasbon'),
            style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 54)),
          ),
          if (!waiting && blocked.isNotEmpty) ...[const SizedBox(height: 10), NoticeBox(blocked, amber, Icons.info_outline_rounded)],
          SectionTitle('Riwayat kasbon (${loans.length})'),
          if (loans.isNotEmpty) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in const [('', 'Semua'), ('pending', 'Menunggu'), ('active', 'Berjalan'), ('paid', 'Lunas'), ('rejected', 'Ditolak')])
                PickChip(f.$2, selected: _filter == f.$1, onTap: () => setState(() => _filter = f.$1)),
            ]),
            const SizedBox(height: 12),
          ],
          if (shown.isEmpty)
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: EmptyBox(loans.isEmpty ? 'Belum ada kasbon.' : 'Tidak ada kasbon dengan status ini.', icon: Icons.account_balance_wallet_outlined),
            )
          else
            ResponsiveGrid(gap: 10, children: [for (final l in shown) _LoanCard(l, onCancel: () => _cancel(l, reload))]),
        ]);
      },
    ),
  );
}

// ------------------------------------------------------------------ overview

/// The employee's cash advance balance: limit minus what is still owed minus what is waiting for approval.
class _Hero extends StatelessWidget {
  const _Hero(this.loans, this.policy);
  final List<Map<String, dynamic>> loans;
  final Map<String, dynamic> policy;

  @override
  Widget build(BuildContext context) {
    final installment = loans.where((l) => l['status'] == 'active').fold<num>(0, (s, l) => s + toNum(l['installment']));
    final used = toNum(policy['used']);
    final pending = toNum(policy['pending']);
    final limit = policy['limit'] == null ? null : toNum(policy['limit']);
    final available = policy['available'] == null ? null : toNum(policy['available']);
    // A limit may be configured but not computable yet (e.g. salary not filled in).
    final balance = available != null ? Fmt.rupiah(available) : (policy['limited'] == true ? 'Belum tersedia' : 'Tanpa batas');

    return HeroCard(
      colors: const [Color(0xFF0C4A6E), Color(0xFF0284C7), Color(0xFF2DD4BF)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const GlassPill('Kasbon karyawan', icon: Icons.account_balance_wallet_rounded),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Saldo kasbon', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(balance, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -.8)),
              ),
              const SizedBox(height: 4),
              Text(
                limit != null ? 'dari batas ${Fmt.rupiah(limit)}' : (policy['limited'] == true ? 'Batas belum bisa dihitung.' : 'Gym belum menetapkan batas nominal.'),
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
              if (installment > 0)
                Text('Cicilan berjalan ${Fmt.rupiah(installment)} per bulan', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ]),
          ),
          if (limit != null && limit > 0) ...[
            const SizedBox(width: 12),
            Ring(
              value: ((available ?? 0) / limit).clamp(0, 1).toDouble(),
              size: 92,
              stroke: 8,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${((available ?? 0) / limit * 100).floor()}%', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
                const Text('tersedia', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: StatBox('Sisa utang', Fmt.rupiah(used))),
          const SizedBox(width: 10),
          Expanded(child: StatBox('Menunggu', Fmt.rupiah(pending))),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ history

class _LoanCard extends StatelessWidget {
  const _LoanCard(this.l, {required this.onCancel});
  final Map<String, dynamic> l;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final status = str(l['status']);
    final (label, color) = _status(status);
    final inactive = status == 'rejected' || status == 'withdrawn';
    final running = status == 'active' || status == 'paid' || status == 'cancelled';
    final amount = toNum(l['amount']);
    final note = str(l['note']);
    final payments = asList(l['payments']).map(asMap).toList();

    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Tag(label, color))),
          const SizedBox(width: 10),
          Text(Fmt.date(l['requested_at']), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hint)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.account_balance_wallet_rounded, size: 20, color: inactive ? hint : brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              Fmt.rupiah(amount),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: inactive ? hint : null, decoration: status == 'withdrawn' ? TextDecoration.lineThrough : null),
            ),
          ),
        ]),
        Padding(padding: const EdgeInsets.only(top: 3, left: 28), child: Text(str(l['title'], '-'), style: TextStyle(color: hint, fontSize: 12.5))),
        const SizedBox(height: 10),
        _row(context, 'Cicilan per bulan', Fmt.rupiah(l['installment'])),
        _row(context, running ? 'Mulai dipotong' : 'Rencana potong', _month(l['start_period'])),
        if (running) ...[
          const SizedBox(height: 8),
          SoftProgress(amount > 0 ? toNum(l['paid']) / amount : 0, height: 7, color: emerald),
          const SizedBox(height: 6),
          _row(context, 'Sudah dibayar', Fmt.rupiah(l['paid'])),
          _row(context, 'Sisa', Fmt.rupiah(l['remaining'])),
          for (final p in payments) _row(context, 'Potongan ${Fmt.date(p['period'], pattern: 'MMM yyyy')}', Fmt.rupiah(p['amount'])),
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

class _LoanForm extends StatefulWidget {
  const _LoanForm(this.policy);

  /// Limits for this employee; a null value means "no limit".
  final Map<String, dynamic> policy;

  @override
  State<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<_LoanForm> {
  num? _limit(String key) => widget.policy[key] == null ? null : toNum(widget.policy[key]);

  /// Tenor choices, never beyond the configured maximum (which is always offered itself).
  List<int> get _tenors {
    final max = _limit('max_tenor')?.toInt();
    if (max == null) return const [1, 2, 3, 6, 12];
    return {for (final n in const [1, 2, 3, 6, 12, 18, 24]) if (n < max) n, max}.toList();
  }

  /// Why the current input breaks a limit (the server checks the same rules).
  String? get _problem {
    final amount = _limit('max_amount');
    final installment = _limit('max_installment');
    if (amount != null && _value > amount) return 'Nominal melebihi saldo kasbon: tersedia ${Fmt.rupiah(amount)}.';
    if (installment != null && _installment > installment) return 'Cicilan melebihi batas ${Fmt.rupiah(installment)} per bulan. Pilih cicilan lebih lama atau kurangi nominal.';
    return null;
  }

  final _amount = TextEditingController();
  final _title = TextEditingController();
  int? _tenor;
  int _startIn = 0; // months from the current one
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text) ?? 0;

  /// Monthly deduction, rounded up; the last one is only what is left.
  int get _installment => _tenor == null ? 0 : (_value / _tenor!).ceil();

  DateTime _start(int offset) => DateTime(DateTime.now().year, DateTime.now().month + offset);

  bool get _ready => _value > 0 && _tenor != null && _title.text.trim().isNotEmpty && _problem == null;

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.api.post(_base, body: {
        'title': _title.text.trim(),
        'amount': _value,
        'installment': _installment,
        'start_period': Fmt.ymd(_start(_startIn)).substring(0, 7),
      });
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

  InputDecoration _decoration(String hint, {String? prefix}) => InputDecoration(
    hintText: hint,
    prefixText: prefix,
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: brand.withValues(alpha: .05),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
  );

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hint = Theme.of(context).hintColor;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92 - mq.viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
            child: Row(children: [
              const IconChip(Icons.account_balance_wallet_rounded, color: brand, size: 46, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Ajukan kasbon', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text('Perlu persetujuan finance atau manager', style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_limit('max_amount') != null || _limit('max_installment') != null || _limit('max_tenor') != null) ...[
                  const SizedBox(height: 14),
                  NoticeBox(
                    [
                      if (_limit('max_amount') != null) 'Saldo tersedia ${Fmt.rupiah(_limit('max_amount'))}',
                      if (_limit('max_installment') != null) 'cicilan maks. ${Fmt.rupiah(_limit('max_installment'))}/bulan',
                      if (_limit('max_tenor') != null) 'paling lama ${_limit('max_tenor')!.toInt()} bulan',
                    ].join(' • '),
                    brand,
                    Icons.rule_rounded,
                  ),
                ],
                _label('Nominal kasbon'),
                TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  decoration: _decoration('0', prefix: 'Rp '),
                  onChanged: (_) => setState(() => _error = null),
                ),
                if (_value > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(Fmt.rupiah(_value), style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w700))),
                _label('Dicicil'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in _tenors) PickChip('$n bulan', selected: _tenor == n, onTap: () => setState(() => _tenor = n)),
                ]),
                _label('Mulai dipotong dari gaji'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in const [0, 1, 2]) PickChip(_month(Fmt.ymd(_start(i))), selected: _startIn == i, onTap: () => setState(() => _startIn = i)),
                ]),
                _label('Keperluan'),
                TextField(
                  controller: _title,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration('Contoh: biaya pengobatan'),
                  onChanged: (_) => setState(() => _error = null),
                ),
                if (_problem != null) ...[const SizedBox(height: 14), NoticeBox(_problem!, rose, Icons.error_outline_rounded)],
                if (_value > 0 && _tenor != null && _problem == null) ...[
                  const SizedBox(height: 14),
                  NoticeBox('Potongan ${Fmt.rupiah(_installment)} per bulan selama $_tenor bulan, mulai gaji ${_month(Fmt.ymd(_start(_startIn)))}.', emerald, Icons.calculate_rounded),
                ],
                if (_error != null) ...[const SizedBox(height: 12), NoticeBox(_error!, rose, Icons.error_outline_rounded)],
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _ready && !_busy ? _send : null,
                icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 19),
                label: Text(_ready ? 'Kirim pengajuan' : 'Lengkapi pengajuan'),
                style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
