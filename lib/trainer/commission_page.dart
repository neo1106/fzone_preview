import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Trainer's own PT commission per month: running estimate, or the payslip figures once payroll is final.
class TrainerCommissionPage extends StatefulWidget {
  const TrainerCommissionPage({super.key});

  @override
  State<TrainerCommissionPage> createState() => _TrainerCommissionPageState();
}

class _TrainerCommissionPageState extends State<TrainerCommissionPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String get _key => Fmt.ymd(_month).substring(0, 7);

  bool get _isCurrent => _month.year == DateTime.now().year && _month.month == DateTime.now().month;

  void _shift(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  Future<Map<String, dynamic>> _load() async =>
      asMap((await Session.instance.api.get('/trainer/commission', query: {'month': _key}))['data']);

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Komisi',
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(children: [
          IconButton(tooltip: 'Bulan sebelumnya', icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _shift(-1)),
          Expanded(
            child: Text(
              Fmt.date(Fmt.ymd(_month), pattern: 'MMMM yyyy'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
          IconButton(tooltip: 'Bulan berikutnya', icon: const Icon(Icons.chevron_right_rounded), onPressed: _isCurrent ? null : () => _shift(1)),
        ]),
      ),
      Expanded(
        child: AsyncBody<Map<String, dynamic>>(
          key: ValueKey(_key),
          load: _load,
          builder: (context, data, reload) => _content(context, data),
        ),
      ),
    ]),
  );

  Widget _content(BuildContext context, Map<String, dynamic> data) {
    final d = asMap(data['detail']);
    final isFinal = data['final'] == true;
    final leader = str(d['level']) == 'leader';
    final tier = str(d['tier']);
    final sales = asList(data['sales']).map(asMap).toList();
    final penalty = toNum(d['penalty']).toInt();

    return pageList([
      HeroCard(
        colors: const [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GlassPill(isFinal ? 'Final' : 'Estimasi', icon: isFinal ? Icons.verified_rounded : Icons.hourglass_top_rounded),
          const SizedBox(height: 14),
          const Text('Komisi PT bersih', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(Fmt.rupiah(data['total']), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1)),
          ),
          const SizedBox(height: 6),
          Text(
            isFinal ? 'Sesuai slip gaji bulan ini.' : 'Dihitung dari data saat ini, masih bisa berubah sampai payroll difinalkan.',
            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ]),
      ),
      if (d.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Panel(child: EmptyBox('Belum ada komisi pada bulan ini.', icon: Icons.payments_outlined)),
        )
      else ...[
        const SectionTitle('Rincian'),
        Panel(
          child: Column(children: [
            _line(context, leader ? 'Trainer Leader' : 'Trainer Member', leader ? (tier.isEmpty ? '-' : tier) : (tier.isEmpty ? 'Belum tier' : 'Tier $tier')),
            _line(context, 'Conduct personal', Fmt.rupiah(d['personal_sub']), sub: '${toNum(d['paid_personal']).toInt()} x ${Fmt.rupiah(d['fee'])}'),
            _line(context, 'Conduct couple', Fmt.rupiah(d['couple_sub']), sub: '${toNum(d['couple']).toInt()} x ${Fmt.rupiah(d['couple_fee'])}'),
            _line(context, 'PT Sales (perpanjangan)', Fmt.rupiah(d['sales_sub']), sub: '${Fmt.rupiah(d['sales_value'])} x ${toNum(d['sales_percent'])}%'),
            if (leader) _line(context, 'Club Bonus', Fmt.rupiah(d['club_bonus'])),
            const Divider(),
            _line(context, 'Komisi PT bersih', Fmt.rupiah(d['total']), bold: true),
          ]),
        ),
        if (!leader) ...[
          const SectionTitle('Sertifikasi'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${toNum(d['certs']).toInt()} dari ${toNum(d['required']).toInt()} sertifikasi', style: const TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(
                penalty > 0
                    ? 'Conduct personal dipotong $penalty: ${toNum(d['personal']).toInt()} menjadi ${toNum(d['paid_personal']).toInt()}. Nilai potongan ${Fmt.rupiah(d['deduction'])} (sudah diperhitungkan di komisi bersih).'
                    : 'Tidak ada potongan conduct.',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: Theme.of(context).hintColor),
              ),
            ]),
          ),
        ],
      ],
      if (sales.isNotEmpty) ...[
        const SectionTitle('Perpanjangan bulan ini'),
        Panel(
          child: Column(children: [
            for (final s in sales)
              _line(context, pick(s, ['member'], '-'), Fmt.rupiah(s['amount']), leading: Avatar(name: pick(s, ['member'], '?'), photo: s['photo'], size: 40), sub: [pick(s, ['package']), Fmt.date(s['date'], pattern: 'd MMM')].where((e) => e.isNotEmpty).join(' • ')),
          ]),
        ),
      ],
    ]);
  }

  Widget _line(BuildContext context, String label, String value, {String? sub, bool bold = false, Widget? leading}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      if (leading != null) ...[leading, const SizedBox(width: 10)],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, fontSize: 13.5)),
          if (sub != null && sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
        ]),
      ),
      const SizedBox(width: 10),
      Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: bold ? 15 : 13.5)),
    ]),
  );
}
