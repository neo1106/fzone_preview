import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/responsive.dart';
import '../ui/modern.dart';
import 'buy_page.dart';
import 'package_cards.dart' show tierColors;
import 'pay_sheet.dart';
import 'payment_panel.dart';

/// Member subscriptions: what is active (membership, private training, class credits),
/// the history as a timeline, and payments (including orders waiting at the cashier).
class MembershipPage extends StatelessWidget {
  const MembershipPage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          const Expanded(
            child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: 'Aktif'), Tab(text: 'Riwayat'), Tab(text: 'Pembayaran')]),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => openBuyPage(context),
            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
            label: const Text('Beli'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 16)),
          ),
        ]),
      ),
      const Expanded(child: TabBarView(children: [_ActivePane(), _HistoryPane(), _PaymentsPane()])),
    ]),
  );
}

String _subName(Map<String, dynamic> s) => pick(asMap(s['membership']), ['name'], pick(s, ['membership_name', 'package_name', 'name'], 'Membership'));

const _orange = [Color(0xFF7C2D12), Color(0xFFEA580C), Color(0xFFF59E0B)];

// ============================================================================ ACTIVE

class _ActivePane extends StatefulWidget {
  const _ActivePane();

  @override
  State<_ActivePane> createState() => _ActivePaneState();
}

class _ActivePaneState extends State<_ActivePane> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Future<Map<String, dynamic>> _load() async {
    final api = Session.instance.api;
    Future<Map<String, dynamic>> safe(Future<Map<String, dynamic>> f) => f.catchError((_) => <String, dynamic>{});
    final r = await Future.wait([
      api.get('/member/memberships/active'),
      safe(api.get('/member/private-training/subscriptions')),
      safe(api.get('/member/classes/my-packages')),
      safe(api.get('/member/memberships/packages')),
    ]);
    // Renewal needs the price, which the "active" endpoint does not send: look it up from the package list.
    final pk = r[3]['data'];
    final prices = <int, num>{
      for (final m in asList(pk is Map ? pk['packages'] : pk).map(asMap)) toNum(m['id']).toInt(): toNum(m['price']),
    };
    return {
      'memberships': asList(r[0]['data']).map(asMap).toList(),
      'pt': asList(r[1]['data']).map(asMap).where((p) => str(p['status']).isEmpty || str(p['status']).toLowerCase() == 'active').toList(),
      'credits': asList(r[2]['data']).map(asMap).where((c) => c['is_active'] == true).toList(),
      'prices': prices,
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AsyncBody<Map<String, dynamic>>(
      load: _load,
      builder: (context, d, reload) {
        final memberships = (d['memberships'] as List).cast<Map<String, dynamic>>();
        final pt = (d['pt'] as List).cast<Map<String, dynamic>>();
        final credits = (d['credits'] as List).cast<Map<String, dynamic>>();
        final prices = d['prices'] as Map<int, num>;
        final empty = memberships.isEmpty && pt.isEmpty && credits.isEmpty;

        return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), [
          if (empty) const _EmptyActive(),
          ResponsiveGrid(children: [
            for (final s in memberships)
              _MembershipCard(
                s,
                onRenew: () async {
                  final id = toNum(asMap(s['membership'])['id']).toInt();
                  final done = await showPaySheet(context, Product(kind: ProductKind.renew, id: toNum(s['id']).toInt(), name: 'Perpanjang ${_subName(s)}', price: prices[id] ?? 0));
                  if (done == true) reload();
                },
              ),
          ]),
          if (memberships.isNotEmpty) const SizedBox(height: 14),
          if (pt.isNotEmpty) ...[
            const SectionTitle('Private training'),
            ResponsiveGrid(gap: 10, children: [for (final p in pt) _PtCard(p)]),
          ],
          if (credits.isNotEmpty) ...[
            const SectionTitle('Kredit kelas'),
            ResponsiveGrid(gap: 10, children: [for (final c in credits) _CreditCard(c)]),
          ],
          if (!empty) ...[
            const SizedBox(height: 6),
            Panel(
              onTap: () => openBuyPage(context),
              child: Row(children: [
                const IconChip(Icons.shopping_bag_rounded, color: emerald, filled: true),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tambah paket', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    SizedBox(height: 2),
                    Text('Membership, private training, atau paket kelas.', style: TextStyle(fontSize: 12.5)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: Theme.of(context).hintColor),
              ]),
            ),
          ],
        ]);
      },
    );
  }
}

class _EmptyActive extends StatelessWidget {
  const _EmptyActive();

  @override
  Widget build(BuildContext context) => HeroCard(
    onTap: () => openBuyPage(context),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const GlassPill('Belum ada langganan aktif', icon: Icons.info_outline_rounded),
      const SizedBox(height: 14),
      const Text('Mulai perjalanan\nfitness kamu', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.5)),
      const SizedBox(height: 8),
      const Text('Pilih membership, private training, atau paket kelas yang paling cocok.', style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 18),
      GlassButton(label: 'Lihat paket', icon: Icons.arrow_forward_rounded, onTap: () => openBuyPage(context), solid: true),
    ]),
  );
}

class _MembershipCard extends StatelessWidget {
  const _MembershipCard(this.s, {required this.onRenew});
  final Map<String, dynamic> s;
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) {
    final name = _subName(s);
    final soon = s['is_expiring_soon'] == true;
    final days = toNum(s['days_remaining']).toInt().clamp(0, 100000);
    final start = Fmt.parse(s['start_date']);
    final end = Fmt.parse(s['end_date']);
    var used = 0.0;
    if (start != null && end != null && end.isAfter(start)) used = (DateTime.now().difference(start).inHours / end.difference(start).inHours).clamp(0.0, 1.0);
    final branch = str(asMap(s['branch'])['name']);
    return HeroCard(
      colors: soon ? _orange : tierColors(name),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          GlassPill(soon ? 'Segera berakhir' : 'Aktif', icon: soon ? Icons.hourglass_bottom_rounded : Icons.verified_rounded),
          if (branch.isNotEmpty) GlassPill(branch, icon: Icons.location_on_rounded),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.5))),
          const SizedBox(width: 12),
          Ring(
            value: 1 - used,
            size: 84,
            stroke: 7,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$days', style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900, height: 1)),
              const Text('hari lagi', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _dateBox('Mulai', Fmt.date(s['start_date']))),
          const SizedBox(width: 10),
          Expanded(child: _dateBox('Berakhir', Fmt.date(s['end_date']))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          GlassButton(label: 'Perpanjang', icon: Icons.autorenew_rounded, onTap: onRenew, solid: true),
          const SizedBox(width: 10),
          GlassButton(label: 'QR check-in', icon: Icons.qr_code_2_rounded, onTap: () => AppNav.select(2)),
        ]),
      ]),
    );
  }

  Widget _dateBox(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
    ]),
  );
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, this.color);
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: Stack(children: [
      Container(height: 8, color: color.withValues(alpha: .15)),
      FractionallySizedBox(widthFactor: value.clamp(0.0, 1.0), child: Container(height: 8, color: color)),
    ]),
  );
}

class _PtCard extends StatelessWidget {
  const _PtCard(this.p);
  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final total = toNum(p['sessions_total']).toInt();
    final left = toNum(p['sessions_remaining']).toInt();
    final used = toNum(p['sessions_used']).toInt();
    final trainer = asMap(p['trainer']);
    final soon = p['is_expiring_soon'] == true;
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: pick(trainer, ['name'], '?'), photo: trainer['avatar'], size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(asMap(p['package']), ['name'], 'Private Training'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
              Text(pick(trainer, ['name']).isEmpty ? 'Trainer belum dipilih' : 'Trainer ${pick(trainer, ['name'])}', style: TextStyle(fontSize: 12.5, color: hint)),
            ]),
          ),
          if (p['is_priority'] == true) const StatusChip('active') else if (soon) const StatusChip('pending'),
        ]),
        const SizedBox(height: 14),
        _Bar(total > 0 ? used / total : 0, violet),
        const SizedBox(height: 8),
        Row(children: [
          Text('$used dari $total sesi terpakai', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('Sisa $left', style: const TextStyle(fontWeight: FontWeight.w900, color: violet)),
        ]),
        const SizedBox(height: 4),
        Text('Berlaku hingga ${Fmt.date(p['end_date'])}${toNum(p['days_remaining']) > 0 ? ' • ${toNum(p['days_remaining']).round()} hari lagi' : ''}', style: TextStyle(fontSize: 12, color: soon ? amber : hint, fontWeight: soon ? FontWeight.w800 : FontWeight.w500)),
      ]),
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard(this.c);
  final Map<String, dynamic> c;

  @override
  Widget build(BuildContext context) {
    final pkg = asMap(c['package']);
    final left = toNum(c['remaining_credits']).toInt();
    final total = toNum(pkg['credits_count']).toInt();
    final all = c['all_classes'] != false;
    final names = asList(c['class_names']).map((e) => str(e)).where((e) => e.isNotEmpty).toList();
    final hint = Theme.of(context).hintColor;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconChip(Icons.confirmation_number_rounded, color: emerald, filled: true),
          const SizedBox(width: 12),
          Expanded(child: Text(pick(pkg, ['name'], 'Paket kelas'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
          Text.rich(TextSpan(children: [
            TextSpan(text: '$left', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: emerald)),
            if (total > 0) TextSpan(text: '/$total', style: TextStyle(fontSize: 13, color: hint, fontWeight: FontWeight.w700)),
          ])),
        ]),
        if (total > 0) ...[const SizedBox(height: 12), _Bar(left / total, emerald)],
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (c['is_priority'] == true) _tag('Prioritas', emerald),
          if (all) _tag('Semua kelas', hint) else for (final n in names.take(6)) _tag(n, hint),
        ]),
      ]),
    );
  }

  Widget _tag(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
  );
}

// ============================================================================ HISTORY

class _HistoryPane extends StatefulWidget {
  const _HistoryPane();

  @override
  State<_HistoryPane> createState() => _HistoryPaneState();
}

class _HistoryPaneState extends State<_HistoryPane> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AsyncBody<List<Map<String, dynamic>>>(
      load: () async => asList((await Session.instance.api.get('/member/memberships/history'))['data']).map(asMap).toList()
        ..sort((a, b) => str(b['start_date']).compareTo(str(a['start_date']))),
      builder: (context, items, reload) {
        if (items.isEmpty) return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), const [Panel(child: EmptyBox('Belum ada riwayat langganan.', icon: Icons.history_rounded))]);
        return pageList(padding: const EdgeInsets.fromLTRB(16, 10, 16, 110), [
          for (var i = 0; i < items.length; i++) _TimelineRow(items[i], first: i == 0, last: i == items.length - 1),
        ]);
      },
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow(this.s, {required this.first, required this.last});
  final Map<String, dynamic> s;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final status = str(s['status']).toLowerCase();
    final color = switch (status) {
      'active' => emerald,
      'cancelled' || 'canceled' => rose,
      'pending' => amber,
      _ => Colors.blueGrey,
    };
    final hint = Theme.of(context).hintColor;
    final amount = toNum(s['amount_paid'] ?? s['price']);
    final start = Fmt.parse(s['start_date']);
    final end = Fmt.parse(s['end_date']);
    final days = start != null && end != null ? end.difference(start).inDays : 0;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 26,
          child: Column(children: [
            Container(width: 2, height: 18, color: first ? Colors.transparent : Theme.of(context).dividerColor),
            Container(height: 14, width: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 3), boxShadow: [BoxShadow(color: color.withValues(alpha: .4), blurRadius: 8)])),
            Expanded(child: Container(width: 2, color: last ? Colors.transparent : Theme.of(context).dividerColor)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(_subName(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
                  StatusChip(str(s['status'])),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(Icons.event_rounded, size: 15, color: hint),
                  const SizedBox(width: 5),
                  Expanded(child: Text('${Fmt.date(s['start_date'])} – ${Fmt.date(s['end_date'])}${days > 0 ? ' • $days hari' : ''}', style: TextStyle(fontSize: 12.5, color: hint))),
                ]),
                if (amount > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(Fmt.rupiah(amount), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

// ============================================================================ PAYMENTS

class _PaymentsPane extends StatefulWidget {
  const _PaymentsPane();

  @override
  State<_PaymentsPane> createState() => _PaymentsPaneState();
}

class _PaymentsPaneState extends State<_PaymentsPane> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static IconData _icon(String source) {
    final s = source.toLowerCase();
    if (s.contains('class')) return Icons.groups_rounded;
    if (s.contains('private') || s.contains('pt')) return Icons.fitness_center_rounded;
    return Icons.card_membership_rounded;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AsyncBody<List<Map<String, dynamic>>>(
      load: () async {
        final res = await Session.instance.api.get('/member/memberships/payment-history');
        final data = res['data'];
        return asList(data is Map && data['payments'] != null ? data['payments'] : data).map(asMap).toList();
      },
      builder: (context, items, reload) {
        final hint = Theme.of(context).hintColor;
        final paid = items.where((p) => {'paid', 'success', 'completed'}.contains(str(p['status']).toLowerCase())).fold<num>(0, (sum, p) => sum + toNum(p['amount']));
        return pageList(padding: const EdgeInsets.fromLTRB(16, 6, 16, 110), [
          const _CashierOrdersSection(),
          if (items.isNotEmpty)
            Panel(
              child: Row(children: [
                const IconChip(Icons.receipt_long_rounded, color: brand, filled: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Total dibayar', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w700)),
                    Text(Fmt.rupiah(paid), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.4)),
                  ]),
                ),
                Text('${items.length} transaksi', style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w700)),
              ]),
            ),
          if (items.isEmpty)
            const Panel(child: EmptyBox('Belum ada riwayat pembayaran.', icon: Icons.receipt_long_outlined))
          else ...[
            const SectionTitle('Transaksi'),
            for (final p in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PaymentCard(p, icon: _icon(str(p['source'])))),
          ],
        ]);
      },
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard(this.p, {required this.icon});
  final Map<String, dynamic> p;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final retry = p['can_retry'] == true && str(p['payment_url']).isNotEmpty;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconChip(icon, color: brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pick(p, ['description', 'package_name', 'source'], 'Pembayaran'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.2)),
              const SizedBox(height: 2),
              Text('${pick(p, ['payment_method_name', 'payment_method'], '-')} • ${Fmt.dateTime(p['paid_at'] ?? p['created_at'])}', style: TextStyle(fontSize: 12, color: hint)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(Fmt.rupiah(p['amount']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 4),
            StatusChip(str(p['status'])),
          ]),
        ]),
        if (retry)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PillLink('Lihat cara bayar', icon: Icons.payments_outlined, onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: PaymentPanel(order: p, methodName: pick(p, ['payment_method_name', 'payment_method'])))),
              )),
            ),
          ),
      ]),
    );
  }
}

/// The member's open orders at the cashier (joined from "Bayar di kasir").
class _CashierOrdersSection extends StatefulWidget {
  const _CashierOrdersSection();

  @override
  State<_CashierOrdersSection> createState() => _CashierOrdersSectionState();
}

class _CashierOrdersSectionState extends State<_CashierOrdersSection> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/member/cashier-orders');
    return asList(res['data']).map(asMap).toList();
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _cancel(Map<String, dynamic> o) async {
    if (!await confirm(context, 'Batalkan pesanan', 'Batalkan pesanan ${o['queue_number']} di antrian kasir?', action: 'Batalkan')) return;
    if (!mounted) return;
    final ok = await runAction(context, () => Session.instance.api.delete('/member/cashier-orders/${o['id']}'), success: 'Pesanan dibatalkan.');
    if (ok != null) _refresh();
  }

  static const _labels = {
    'waiting': 'Menunggu kasir',
    'called': 'Dipanggil',
    'serving': 'Sedang dilayani',
    'completed': 'Selesai',
    'cancelled': 'Dibatalkan',
    'no_show': 'Tidak hadir',
  };

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snap) {
      final orders = (snap.data ?? const <Map<String, dynamic>>[]).where((o) => {'waiting', 'called', 'serving'}.contains(str(o['status']))).toList();
      if (orders.isEmpty) return const SizedBox.shrink();
      final hint = Theme.of(context).hintColor;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('Antrian kasir', trailing: IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: 'Segarkan')),
        for (final o in orders.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HeroCard(
              colors: const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    const Text('NO.', style: TextStyle(color: brand, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 1)),
                    Text(str(o['queue_number']), style: const TextStyle(color: brand, fontWeight: FontWeight.w900, fontSize: 22, height: 1.05)),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(pick(o, ['item_name'], 'Pesanan'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, height: 1.2)),
                    const SizedBox(height: 3),
                    Text([pick(o, ['item_type_label']), if (o['price'] != null) Fmt.rupiah(o['price'])].where((e) => e.isNotEmpty).join(' • '), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 6),
                    GlassPill('${_labels[str(o['status'])] ?? str(o['status'])}${o['position'] != null ? ' • urutan ke-${o['position']}' : ''}', icon: Icons.storefront_rounded),
                  ]),
                ),
                if (str(o['status']) == 'waiting') TextButton(onPressed: () => _cancel(o), style: TextButton.styleFrom(foregroundColor: Colors.white), child: Text('Batalkan', style: TextStyle(color: Colors.white.withValues(alpha: .9), fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
        Text('Datang ke kasir dengan nomor antrian untuk menyelesaikan pembayaran.', style: TextStyle(fontSize: 12, color: hint)),
        const SizedBox(height: 14),
      ]);
    },
  );
}
