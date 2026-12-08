import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'leave_page.dart';
import 'loan_page.dart';
import 'overtime_page.dart';
import 'reimbursement_page.dart';
import 'schedule_work_page.dart';

const _base = '/staff/documents';

void _open(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

Widget _row(BuildContext context, String label, String value, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w900 : FontWeight.w600))),
    const SizedBox(width: 10),
    Text(value, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w900 : FontWeight.w800)),
  ]),
);

/// Trainer's own employee documents: leave, payslips and cash advances.
class TrainerDocumentsPage extends StatelessWidget {
  const TrainerDocumentsPage({super.key, this.embedded = false});

  /// Shown as a bottom-navigation tab, without its own app bar.
  final bool embedded;

  Widget _item(BuildContext context, String title, String hint, IconData icon, Color color, Widget page) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Panel(
      onTap: () => _open(context, page),
      child: Row(children: [
        IconChip(icon, color: color, size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text(hint, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => embedded ? _body(context) : SubPage(title: 'Dokumen', body: _body(context));

  Widget _body(BuildContext context) => pageList([
      _item(context, 'Cuti', 'Saldo, pengajuan, dan riwayat', Icons.event_available_rounded, brand, const TrainerLeavePage()),
      _item(context, 'Lembur', 'Pengajuan dan riwayat lembur', Icons.more_time_rounded, violet, const OvertimePage()),
      _item(context, 'Reimburse', 'Ajukan penggantian biaya dengan foto bukti', Icons.request_quote_rounded, rose, const ReimbursementPage()),
      _item(context, 'Jadwal Kerja', 'Shift dan hari libur', Icons.calendar_month_rounded, const Color(0xFF0891B2), const WorkSchedulePage()),
      _item(context, 'Slip Gaji', 'Slip yang sudah final dan unduh PDF', Icons.receipt_long_rounded, emerald, const _PayslipsPage()),
      _item(context, 'Kasbon', 'Pengajuan, sisa pinjaman, dan cicilan', Icons.account_balance_wallet_rounded, amber, const TrainerLoanPage()),
    ]);
}

// ------------------------------------------------------------------ Slip gaji

class _PayslipsPage extends StatelessWidget {
  const _PayslipsPage();

  Future<void> _pdf(BuildContext context, Object? id) async {
    final res = await runAction(context, () => Session.instance.api.get('$_base/payslips/$id/pdf-link'));
    final path = str(asMap(res?['data'])['path']);
    if (path.isEmpty) return;
    final ok = await launchUrl(Uri.parse(AppConfig.apiBase).resolve(path), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) toast(context, 'PDF tidak bisa dibuka.', error: true);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Slip Gaji',
    body: AsyncBody<List<Map<String, dynamic>>>(
      load: () async => asList(asMap((await Session.instance.api.get('$_base/payslips'))['data'])['payslips']).map(asMap).toList(),
      builder: (context, slips, reload) => pageList([
        if (slips.isEmpty) const Panel(child: EmptyBox('Belum ada slip gaji.\nSlip muncul setelah payroll difinalkan.', icon: Icons.receipt_long_outlined)),
        for (final p in slips)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                shape: const Border(),
                title: Text(Fmt.date(p['period'], pattern: 'MMMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text(Fmt.rupiah(p['net']), style: const TextStyle(color: emerald, fontWeight: FontWeight.w900)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: _detail(context, p),
              ),
            ),
          ),
      ]),
    ),
  );

  List<Widget> _detail(BuildContext context, Map<String, dynamic> p) {
    final lines = asList(p['lines']).map(asMap).toList();
    final earnings = lines.where((l) => l['type'] == 'earning').toList();
    final deductions = lines.where((l) => l['type'] == 'deduction').toList();
    return [
      // Base salary is always listed, even when it is zero (zero lines are not stored).
      if (!earnings.any((l) => l['source'] == 'salary')) _row(context, 'Gaji pokok', Fmt.rupiah(0)),
      for (final l in earnings) _row(context, str(l['name']), Fmt.rupiah(l['amount'])),
      _row(context, 'Total pendapatan', Fmt.rupiah(p['gross']), bold: true),
      const Divider(),
      for (final l in deductions) _row(context, str(l['name']), '- ${Fmt.rupiah(l['amount'])}'),
      _row(context, 'Total potongan', '- ${Fmt.rupiah(p['deductions'])}', bold: true),
      const Divider(),
      _row(context, 'Total penerimaan', Fmt.rupiah(p['net']), bold: true),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: () => _pdf(context, p['id']), icon: const Icon(Icons.picture_as_pdf_rounded), label: const Text('Unduh PDF')),
    ];
  }
}
