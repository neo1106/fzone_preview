import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Cashier, marketing and club leader commission per month: running estimate, or payslip figures once final.
class StaffCommissionPage extends StatefulWidget {
  const StaffCommissionPage({super.key, this.embedded = false});

  /// Shown as a bottom-navigation tab, without its own app bar.
  final bool embedded;

  @override
  State<StaffCommissionPage> createState() => _StaffCommissionPageState();
}

class _StaffCommissionPageState extends State<StaffCommissionPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String get _key => Fmt.ymd(_month).substring(0, 7);

  bool get _isCurrent => _month.year == DateTime.now().year && _month.month == DateTime.now().month;

  void _shift(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) => widget.embedded ? _body() : SubPage(title: 'Komisi', body: _body());

  Widget _body() => Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(children: [
          IconButton(tooltip: 'Bulan sebelumnya', icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _shift(-1)),
          Expanded(child: Text(Fmt.date(Fmt.ymd(_month), pattern: 'MMMM yyyy'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
          IconButton(tooltip: 'Bulan berikutnya', icon: const Icon(Icons.chevron_right_rounded), onPressed: _isCurrent ? null : () => _shift(1)),
        ]),
      ),
      Expanded(
        child: AsyncBody<Map<String, dynamic>>(
          key: ValueKey(_key),
          load: () async => asMap((await Session.instance.api.get('/staff/commission', query: {'month': _key}))['data']),
          interval: const Duration(minutes: 2),
          builder: (context, d, reload) => _content(context, d),
        ),
      ),
    ]);

  Widget _content(BuildContext context, Map<String, dynamic> d) {
    final isFinal = d['final'] == true;
    final parts = asList(d['parts']).map(asMap).toList();

    return pageList([
      HeroCard(
        colors: const [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GlassPill(isFinal ? 'Final' : 'Estimasi', icon: isFinal ? Icons.verified_rounded : Icons.hourglass_top_rounded),
          const SizedBox(height: 14),
          const Text('Total komisi', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(Fmt.rupiah(d['total']), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1))),
          const SizedBox(height: 6),
          Text(isFinal ? 'Sesuai slip gaji bulan ini.' : 'Dihitung dari data saat ini, masih bisa berubah sampai payroll difinalkan.', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
      if (parts.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 14), child: Panel(child: EmptyBox('Belum ada komisi pada bulan ini.', icon: Icons.payments_outlined))),
      for (final p in parts) ...[
        SectionTitle(str(p['label'])),
        Panel(
          child: Column(children: [
            for (final r in asList(p['rows']).map(asMap)) _line(context, str(r['label']), str(r['value']), sub: str(r['sub'])),
            if (asList(p['rows']).isNotEmpty) const Divider(),
            _line(context, 'Jumlah', Fmt.rupiah(p['amount']), bold: true),
          ]),
        ),
        if (asList(p['sales']).isNotEmpty) ...[
          SectionTitle(p['key'] == 'cashier' ? 'Perpanjangan bulan ini' : 'Penjualan bulan ini'),
          Panel(
            child: Column(children: [
              for (final s in asList(p['sales']).map(asMap))
                _line(
                  context,
                  pick(s, ['member'], '-'),
                  Fmt.rupiah(s['amount']),
                  sub: [pick(s, ['package']), Fmt.date(s['date'], pattern: 'd MMM')].where((e) => e.isNotEmpty).join(' • '),
                  leading: Avatar(name: pick(s, ['member'], '?'), photo: s['photo'], size: 40),
                ),
            ]),
          ),
        ],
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
