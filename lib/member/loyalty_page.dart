import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _date(Object? value) {
  final d = DateTime.tryParse('${value ?? ''}');
  return d == null ? '-' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

String _number(Object? value) {
  final n = (num.tryParse('${value ?? 0}') ?? 0).round();
  final text = n.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  return n < 0 ? '-$text' : text;
}

/// Short value printed on the ticket stub.
(String, String) _stub(Map<String, dynamic> v) {
  final value = num.tryParse('${v['value']}') ?? 0;
  return switch (v['type']) {
    'amount' => ('Rp ${_number(value)}', 'POTONGAN'),
    'percent' => ('${_number(value)}%', 'DISKON'),
    'external' => ('${v['partner'] ?? 'Mitra'}', 'VOUCHER'),
    _ => ('FREE', 'GRATIS'),
  };
}

List<Color> _colors(Object? type) => switch (type) {
  'amount' => const [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
  'percent' => const [Color(0xFF7C3AED), Color(0xFFA855F7)],
  'external' => const [Color(0xFFEA580C), Color(0xFFF59E0B)],
  _ => const [Color(0xFF047857), Color(0xFF10B981)],
};

/// Voucher picture with its value as a badge; without a picture the value itself fills the space.
class _Art extends StatelessWidget {
  const _Art(this.voucher);
  final Map<String, dynamic> voucher;

  @override
  Widget build(BuildContext context) {
    final (big, small) = _stub(voucher);
    final url = resolveImage(voucher['image']);
    final plain = DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _colors(voucher['type']))),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(big, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1.1)),
              Text(small, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
            ]),
          ),
        ),
      ),
    );
    if (url == null) return plain;
    return Stack(fit: StackFit.expand, children: [
      Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => plain),
      Positioned(
        left: 8,
        top: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: _colors(voucher['type']).first, borderRadius: BorderRadius.circular(99)),
          child: Text(big, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900)),
        ),
      ),
    ]);
  }
}

/// Home card, shown only while the loyalty programme is active.
class LoyaltyCard extends StatelessWidget {
  const LoyaltyCard(this.data, {super.key, required this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final balance = (data['balance'] as num?)?.toInt() ?? 0;
    final ready = (data['ready_vouchers'] as num?)?.toInt() ?? 0;
    final next = asMap(data['next']);
    final hint = ready > 0
        ? '$ready voucher siap dipakai'
        : next.isNotEmpty
        ? '${_number((next['points_cost'] as num) - balance)} poin lagi untuk ${next['name']}'
        : 'Tukarkan poin dengan voucher';
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Row(children: [
              const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_number(balance)} poin', style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<Map<String, dynamic>> _loadLoyalty() async => asMap((await Session.instance.api.get('/member/loyalty'))['data']);

bool _redeeming = false;

/// Confirm, redeem, then show the new code. [onChanged] reloads the caller, also after a refusal.
Future<void> redeemVoucher(BuildContext context, Map<String, dynamic> v, int balance, Future<void> Function() onChanged) async {
  if (_redeeming) return;
  _redeeming = true;
  try {
    final cost = (v['points_cost'] as num).toInt();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => _Sheet(children: [
        if (v['image'] != null) ...[
          SizedBox(width: 220, child: AspectRatio(aspectRatio: 4 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: _Art(v)))),
          const SizedBox(height: 12),
        ],
        Text('Tukar voucher?', style: Theme.of(sheet).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('${v['name']}', textAlign: TextAlign.center),
        if (v['terms'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${v['terms']}', textAlign: TextAlign.center, style: Theme.of(sheet).textTheme.bodySmall)),
        const SizedBox(height: 16),
        _Line('Poin saya', _number(balance)),
        _Line('Dipakai', '-${_number(cost)}'),
        const Divider(),
        _Line('Sisa poin', _number(balance - cost), bold: true),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(sheet, true),
          style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
          child: Text('Tukar ${_number(cost)} poin'),
        ),
        TextButton(onPressed: () => Navigator.pop(sheet, false), child: const Text('Batal')),
      ]),
    );
    if (ok != true || !context.mounted) return;
    final res = await runAction(context, () => Session.instance.api.post('/member/loyalty/redeem', body: {'voucher_id': v['id']}));
    // Reload even after a refusal: balance or stock may have changed.
    await onChanged();
    if (res != null && context.mounted) {
      final data = asMap(res['data']);
      await showVoucherCode(context, {...v, 'name': data['name'] ?? v['name'], 'code': data['code'], 'expires_at': null});
    }
  } finally {
    _redeeming = false;
  }
}

/// QR and code of one redeemed voucher.
Future<void> showVoucherCode(BuildContext context, Map<String, dynamic> r) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheet) {
    final partner = r['type'] == 'external';
    return _Sheet(children: [
      Text('${r['name']}', textAlign: TextAlign.center, style: Theme.of(sheet).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(partner ? 'Gunakan kode ini di ${r['partner'] ?? 'toko mitra'}.' : 'Tunjukkan ke kasir sebelum membayar.', textAlign: TextAlign.center),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: SizedBox(width: 180, height: 180, child: QrImageView(data: '${r['code']}', backgroundColor: Colors.white)),
      ),
      const SizedBox(height: 12),
      SelectableText('${r['code']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2)),
      if (r['expires_at'] != null) Text('Berlaku sampai ${_date(r['expires_at'])}'),
      if (r['terms'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${r['terms']}', textAlign: TextAlign.center, style: Theme.of(sheet).textTheme.bodySmall)),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: () {
          Clipboard.setData(ClipboardData(text: '${r['code']}'));
          Navigator.pop(sheet);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kode disalin.')));
        },
        icon: const Icon(Icons.copy_rounded),
        label: const Text('Salin kode'),
      ),
    ]);
  },
);

/// Why a voucher cannot be redeemed, in words the member can act on.
String? _note(Map<String, dynamic> v, int balance) => v['blocked_reason'] == 'Poin belum cukup'
    ? 'Kurang ${_number((v['points_cost'] as num) - balance)} poin'
    : v['blocked_reason'] as String?;

/// Shop card: picture on top, name, price and the redeem button.
Widget _catalogCard(BuildContext context, Map<String, dynamic> v, int balance, Future<void> Function() onChanged) {
  final scheme = Theme.of(context).colorScheme;
  final can = v['blocked_reason'] == null;
  final short = v['blocked_reason'] == 'Poin belum cukup';
  return Material(
    color: scheme.surface,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: can ? () => redeemVoucher(context, v, balance, onChanged) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(aspectRatio: 4 / 3, child: Opacity(opacity: can || short ? 1 : .5, child: _Art(v))),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v['name']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, height: 1.25)),
              const SizedBox(height: 6),
              const Spacer(),
              Text('${_number(v['points_cost'])} poin', style: const TextStyle(color: violet, fontWeight: FontWeight.w900, fontSize: 14)),
              if (short)
                Padding(padding: const EdgeInsets.only(top: 6), child: LinearProgressIndicator(value: (balance / (v['points_cost'] as num)).clamp(0, 1).toDouble(), minHeight: 5, color: violet, backgroundColor: violet.withValues(alpha: .15))),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: can ? () => redeemVoucher(context, v, balance, onChanged) : null,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 6), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(can ? 'Tukar' : _note(v, balance)!)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    ),
  );
}

/// Two cards per row, both as tall as the taller one.
List<Widget> _twoColumns(List<Widget> cards) => [
  for (var i = 0; i < cards.length; i += 2)
    Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: cards[i]),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
        ]),
      ),
    ),
];

Widget _ownTicket(BuildContext context, Map<String, dynamic> r) => _Ticket(
  voucher: r,
  footer: r['status'] == 'issued' ? (r['expires_at'] != null ? 's/d ${_date(r['expires_at'])}' : 'Siap dipakai') : '${r['status_label']}',
  faded: r['status'] != 'issued',
  action: r['status'] == 'issued' ? 'Pakai' : null,
  onTap: r['status'] == 'issued' ? () => showVoucherCode(context, r) : null,
);

/// Shared scaffold: loads the loyalty data and rebuilds on demand.
class _LoyaltyScaffold extends StatelessWidget {
  const _LoyaltyScaffold({required this.title, required this.children});
  final String title;
  final List<Widget> Function(BuildContext context, Map<String, dynamic> data, Future<void> Function() reload) children;

  @override
  Widget build(BuildContext context) => SubPage(
    title: title,
    body: AsyncBody<Map<String, dynamic>>(load: _loadLoyalty, builder: (context, d, reload) => pageList(children(context, d, reload))),
  );
}

/// Member: loyalty dashboard (balance, ready vouchers, latest point movements).
class LoyaltyPage extends StatelessWidget {
  const LoyaltyPage({super.key});

  @override
  Widget build(BuildContext context) => _LoyaltyScaffold(
    title: 'Poin & Voucher',
    children: (context, d, reload) {
      final mine = asList(d['my_vouchers']).map(asMap).toList();
      final ready = mine.where((r) => r['status'] == 'issued').toList();
      final history = asList(d['history']).map(asMap).toList();
      void open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)).then((_) => reload());

      return [
        _LoyaltyHero(data: d, ready: ready.length, redeemed: mine.where((r) => r['status'] != 'cancelled').length, onShop: () => open(const VoucherShopPage())),
        SectionTitle('Voucher saya', trailing: mine.isEmpty ? null : PillLink('Lihat semua', onTap: () => open(const MyVouchersPage()))),
        if (ready.isEmpty)
          const Panel(child: EmptyBox('Belum ada voucher siap pakai.', icon: Icons.confirmation_number_outlined))
        else
          for (final r in ready.take(2)) _ownTicket(context, r),
        SectionTitle('Riwayat poin', trailing: history.length > 4 ? PillLink('Lihat semua', onTap: () => open(const PointHistoryPage())) : null),
        if (history.isEmpty)
          const Panel(child: EmptyBox('Belum ada riwayat poin.', icon: Icons.history_rounded))
        else
          Panel(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Column(children: [for (final h in history.take(4)) _HistoryRow(h)])),
      ];
    },
  );
}

/// All vouchers that can be redeemed with points.
class VoucherShopPage extends StatelessWidget {
  const VoucherShopPage({super.key});

  @override
  Widget build(BuildContext context) => _LoyaltyScaffold(
    title: 'Tukar Voucher',
    children: (context, d, reload) {
      final balance = (d['balance'] as num?)?.toInt() ?? 0;
      final vouchers = asList(d['vouchers']).map(asMap).toList();
      return [
        Panel(
          child: Row(children: [
            const IconChip(Icons.stars_rounded, color: violet),
            const SizedBox(width: 12),
            const Expanded(child: Text('Poin saya')),
            Text(_number(balance), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ]),
        ),
        const SizedBox(height: 12),
        if (d['active'] != true)
          const Panel(child: Text('Program poin sedang tidak aktif.'))
        else if (vouchers.isEmpty)
          const Panel(child: EmptyBox('Belum ada voucher untuk ditukar.', icon: Icons.card_giftcard_outlined))
        else
          ..._twoColumns([for (final v in vouchers) _catalogCard(context, v, balance, reload)]),
      ];
    },
  );
}

/// Every voucher the member has redeemed.
class MyVouchersPage extends StatelessWidget {
  const MyVouchersPage({super.key});

  @override
  Widget build(BuildContext context) => _LoyaltyScaffold(
    title: 'Voucher Saya',
    children: (context, d, reload) {
      final mine = asList(d['my_vouchers']).map(asMap).toList();
      return [
        if (mine.isEmpty) const Panel(child: EmptyBox('Belum ada voucher.', icon: Icons.confirmation_number_outlined)),
        for (final r in mine) _ownTicket(context, r),
      ];
    },
  );
}

class PointHistoryPage extends StatelessWidget {
  const PointHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => _LoyaltyScaffold(
    title: 'Riwayat Poin',
    children: (context, d, reload) {
      final history = asList(d['history']).map(asMap).toList();
      return [
        if (history.isEmpty)
          const Panel(child: EmptyBox('Belum ada riwayat poin.', icon: Icons.history_rounded))
        else
          Panel(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Column(children: [for (final h in history) _HistoryRow(h)])),
      ];
    },
  );
}

/// Same hero language as the other member pages: pills, big value, ring, three boxes, one button.
class _LoyaltyHero extends StatelessWidget {
  const _LoyaltyHero({required this.data, required this.ready, required this.redeemed, required this.onShop});
  final Map<String, dynamic> data;
  final int ready;
  final int redeemed;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) {
    final balance = (data['balance'] as num?)?.toInt() ?? 0;
    final soon = (data['expiring_30_days'] as num?)?.toInt() ?? 0;
    // The cheapest voucher the member cannot afford yet.
    final next = asList(data['vouchers']).map(asMap).where((v) => (v['points_cost'] as num) > balance && v['blocked_reason'] != 'Stok habis').toList()
      ..sort((a, b) => (a['points_cost'] as num).compareTo(b['points_cost'] as num));
    final progress = next.isEmpty ? 1.0 : (balance / (next.first['points_cost'] as num)).clamp(0, 1).toDouble();

    return HeroCard(
      colors: const [Color(0xFF2E1065), Color(0xFF6D28D9), Color(0xFF2563EB)],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          const GlassPill('Loyalty point', icon: Icons.stars_rounded),
          GlassPill('1 poin / Rp ${_number(data['rupiah_per_point'])}', icon: Icons.shopping_bag_rounded),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(TextSpan(
                  text: _number(balance),
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, height: 1.05),
                  children: const [TextSpan(text: ' poin', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))],
                )),
              ),
              Text(
                next.isEmpty ? 'Semua voucher bisa ditukar' : '${_number((next.first['points_cost'] as num) - balance)} poin lagi untuk ${next.first['name']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.3),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Ring(
            value: progress,
            size: 80,
            stroke: 8,
            child: Text('${(progress * 100).floor()}%', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Box('Siap pakai', '$ready')),
          const SizedBox(width: 10),
          Expanded(child: _Box('Ditukar', '$redeemed')),
          const SizedBox(width: 10),
          Expanded(child: _Box('Hangus 30 hr', _number(soon))),
        ]),
        const SizedBox(height: 14),
        GlassButton(label: 'Tukar voucher', icon: Icons.card_giftcard_rounded, onTap: onShop, solid: true),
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
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
    ]),
  );
}

/// Home: swipeable voucher cards.
class VoucherSlider extends StatelessWidget {
  const VoucherSlider(this.data, {super.key, required this.onChanged});
  final Map<String, dynamic> data;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final balance = (data['balance'] as num?)?.toInt() ?? 0;
    final vouchers = asList(data['vouchers']).map(asMap).toList();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 204,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: vouchers.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final v = vouchers[i];
          final can = v['blocked_reason'] == null;
          return SizedBox(
            width: 210,
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: can
                    ? () => redeemVoucher(context, v, balance, onChanged)
                    : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const VoucherShopPage())).then((_) => onChanged()),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(height: 104, child: _Art(v)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${v['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, height: 1.2)),
                        const Spacer(),
                        Text('${_number(v['points_cost'])} poin', style: const TextStyle(color: violet, fontWeight: FontWeight.w900, fontSize: 13)),
                        Text(can ? 'Ketuk untuk tukar' : _note(v, balance)!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.voucher, required this.footer, this.action, this.onTap, this.faded = false});
  final Map<String, dynamic> voucher;
  final String footer;
  final String? action;
  final VoidCallback? onTap;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (big, small) = _stub(voucher);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: faded ? .55 : 1,
        child: Material(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  width: 80,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _colors(voucher['type']))),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text(big, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900))),
                    Text(small, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
                  ]),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${voucher['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (voucher['terms'] != null)
                        Text('${voucher['terms']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(child: Text(footer, style: const TextStyle(color: violet, fontWeight: FontWeight.w800, fontSize: 13))),
                        if (action != null)
                          FilledButton(
                            onPressed: onTap,
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 16), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            child: Text(action!),
                          ),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.row);
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final points = (row['points'] as num).toInt();
    final plus = points > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        IconChip(plus ? Icons.add_rounded : Icons.remove_rounded, color: plus ? emerald : rose),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${row['note'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(_date(row['date']), style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        Text('${plus ? '+' : ''}${_number(points)}', style: TextStyle(fontWeight: FontWeight.w900, color: plus ? emerald : rose)),
      ]),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      child: SizedBox(width: double.infinity, child: Column(mainAxisSize: MainAxisSize.min, children: children)),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label),
      Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600)),
    ]),
  );
}
