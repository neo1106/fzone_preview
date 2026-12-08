import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'package_cards.dart';
import 'pay_sheet.dart';
import 'pt_package_card.dart';

/// Opens the buy-package page; [tab] 0 = Membership, 1 = Private Training, 2 = Paket Kelas.
Future<void> openBuyPage(BuildContext context, {int tab = 0}) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => BuyPackagePage(initialTab: tab)));

class BuyPackagePage extends StatelessWidget {
  const BuyPackagePage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    initialIndex: initialTab.clamp(0, 2),
    child: const SubPage(
      title: 'Beli paket',
      body: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TabBar(tabs: [Tab(text: 'Membership'), Tab(text: 'Private Training'), Tab(text: 'Paket Kelas')]),
        ),
        Expanded(
          child: TabBarView(children: [
            _PackageList(kind: ProductKind.membership),
            _PackageList(kind: ProductKind.personalTraining),
            _PackageList(kind: ProductKind.classPackage),
          ]),
        ),
      ]),
    ),
  );
}

class _PackageList extends StatefulWidget {
  const _PackageList({required this.kind});
  final ProductKind kind;

  @override
  State<_PackageList> createState() => _PackageListState();
}

class _PackageListState extends State<_PackageList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  ProductKind get kind => widget.kind;

  String get _path => switch (kind) {
    ProductKind.membership => '/member/memberships/packages',
    ProductKind.personalTraining => '/member/private-training/packages',
    _ => '/member/classes/packages',
  };

  IconData get _icon => switch (kind) {
    ProductKind.membership => Icons.card_membership_rounded,
    ProductKind.personalTraining => Icons.sports_gymnastics,
    _ => Icons.confirmation_number_rounded,
  };

  Color get _color => switch (kind) {
    ProductKind.membership => brand,
    ProductKind.personalTraining => violet,
    _ => emerald,
  };

  String get _emptyText => switch (kind) {
    ProductKind.membership => 'Belum ada paket membership yang tersedia.',
    ProductKind.personalTraining => 'Belum ada paket private training yang tersedia.',
    _ => 'Belum ada paket kelas yang tersedia.',
  };

  Future<List<Product>> _load() async {
    final res = await Session.instance.api.get(_path);
    final data = res['data'];
    final list = asList(data is Map && data['packages'] != null ? data['packages'] : data).map(asMap);
    return [
      for (final m in list)
        Product(
          kind: kind,
          id: toNum(m['id']).toInt(),
          name: pick(m, ['name', 'package_name'], 'Paket'),
          price: toNum(m['price'] ?? m['sale_price']),
          note: [
            pick(m, ['duration_text']),
            if (toNum(m['duration_days']) > 0 && pick(m, ['duration_text']).isEmpty) '${toNum(m['duration_days']).toInt()} hari',
            if (toNum(m['credits'] ?? m['total_credits'] ?? m['credits_count']) > 0) '${toNum(m['credits'] ?? m['total_credits'] ?? m['credits_count']).toInt()} kredit',
            if (toNum(m['sessions_count'] ?? m['total_sessions']) > 0) '${toNum(m['sessions_count'] ?? m['total_sessions']).toInt()} sesi',
            if (toNum(m['validity_days']) > 0) 'berlaku ${toNum(m['validity_days']).toInt()} hari',
          ].where((e) => e.isNotEmpty).join(' • '),
          description: pick(m, ['description']),
          subscribed: m['is_already_subscribed'] == true,
          raw: m,
        ),
    ];
  }

  /// Private training: packages only leaders can deliver are listed apart from the rest.
  Widget _ptView(List<Product> products, Future<void> Function() reload) {
    final leader = products.where((p) => audienceOf(p.raw) == PtAudience.leader).toList();
    final others = products.where((p) => audienceOf(p.raw) != PtAudience.leader).toList();
    Widget section(String title, String subtitle, IconData icon, Color color, List<Product> list) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 12),
        child: Row(children: [
          IconChip(icon, color: color, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
            ]),
          ),
        ]),
      ),
      ResponsiveGrid(children: [for (final p in list) PtPackageCard(product: p, onBought: reload)]),
      const SizedBox(height: 14),
    ]);
    return pageList(padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), [
      if (leader.isNotEmpty) section('Paket Leader', 'Dilayani langsung oleh trainer leader', Icons.workspace_premium_rounded, const Color(0xFFD97706), leader),
      if (others.isNotEmpty) section('Paket Trainer', 'Pilih trainer favoritmu', Icons.groups_rounded, violet, others),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AsyncBody<List<Product>>(
      load: _load,
      builder: (context, products, reload) {
        if (products.isEmpty) return pageList([EmptyBox(_emptyText, icon: Icons.shopping_bag_outlined)], padding: const EdgeInsets.fromLTRB(16, 4, 16, 110));
        if (kind == ProductKind.personalTraining) return _ptView(products, reload);
        if (kind == ProductKind.membership || kind == ProductKind.classPackage) {
          return pageList(padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), [
            ResponsiveGrid(children: [
              for (final p in products)
                kind == ProductKind.membership
                    ? MembershipPackageCard(product: p, onBought: reload)
                    : ClassPackageCard(product: p, onBought: reload),
            ]),
          ]);
        }
        return pageList(padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), [
          for (final p in products)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    IconChip(_icon, color: _color, filled: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                        if (p.note.isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 2), child: Text(p.note, style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor))),
                      ]),
                    ),
                    if (p.subscribed) const StatusChip('active'),
                  ]),
                  if (p.description.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 10), child: Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.35))),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: Text(Fmt.rupiah(p.price), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _color))),
                    FilledButton(
                      onPressed: () async {
                        final done = await showPaySheet(context, p);
                        if (done == true) reload();
                      },
                      style: FilledButton.styleFrom(backgroundColor: _color, minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 22)),
                      child: const Text('Beli'),
                    ),
                  ]),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}
