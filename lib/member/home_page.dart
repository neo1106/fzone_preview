import 'package:flutter/material.dart';

import '../common/data_page.dart';
import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/responsive.dart';
import 'assessment_results_page.dart';
import 'attendance_history_page.dart';
import 'birthday_alert.dart';
import 'buy_page.dart';
import 'private_training_page.dart';
import 'promo_banners.dart';
import 'pay_sheet.dart';
import 'friend_page.dart';
import 'leave_page.dart';
import 'loyalty_page.dart';
import 'package_cards.dart';
import 'progress_page.dart';

class MemberHomePage extends StatelessWidget {
  const MemberHomePage({super.key, required this.onNavigate});
  final void Function(int index) onNavigate;

  static final _api = Session.instance.api;

  Future<Map<String, dynamic>> _load() async {
    Future<Map<String, dynamic>> safe(Future<Map<String, dynamic>> f) => f.catchError((_) => <String, dynamic>{});
    final r = await Future.wait([
      safe(_api.get('/member/dashboard')),
      safe(_api.get('/member/memberships/active')),
      safe(_api.get('/member/classes/my-bookings', query: {'status': 'booked'})),
      safe(_api.get('/member/classes/my-packages')),
      safe(_api.get('/member/private-training/subscriptions')),
      safe(_api.get('/member/memberships/packages')),
      safe(_api.get('/member/loyalty/summary')),
      safe(_api.get('/member/friends')),
    ]);
    final dash = asMap(r[0]['data']);
    final member = asMap(dash['member']);
    if (member.isNotEmpty) {
      await Session.instance.updateUser({'name': member['name'], 'photo': member['photo_url'] ?? member['avatar']});
    }
    return {'dashboard': dash, 'active': asList(r[1]['data']), 'bookings': asList(r[2]['data']), 'credits': r[3]['data'], 'pt': asList(r[4]['data']), 'featured': r[5]['data'], 'loyalty': r[6]['data'], 'friends': r[7]['data']};
  }

  @override
  Widget build(BuildContext context) {
    return AsyncBody<Map<String, dynamic>>(
      load: _load,
      builder: (context, d, reload) {
        final dash = asMap(d['dashboard']);
        final stats = asMap(dash['attendance_stats']);
        final quick = asMap(dash['quick_stats']);
        final level = pick(asMap(asMap(dash['member'])['member_level']), ['name']);
        final active = (d['active'] as List).map(asMap).toList();
        final sub = active.isEmpty ? null : active.first;
        final bookings = (d['bookings'] as List).map(asMap).toList();
        // Active class-credit subscriptions: show the priority one, falling back to the first usable.
        final creditSubs = asList(d['credits']).map(asMap).where((c) => c['is_active'] == true).toList();
        final top = creditSubs.isEmpty ? <String, dynamic>{} : creditSubs.firstWhere((c) => c['is_priority'] == true, orElse: () => creditSubs.first);
        final credits = top.isEmpty
            ? <String, dynamic>{}
            : {
                'remaining_credits': top['remaining_credits'],
                'total_credits': asMap(top['package'])['credits_count'],
                'package_name': asMap(top['package'])['name'],
              };
        final ptList = (d['pt'] as List).map(asMap).toList();
        final featuredRaw = d['featured'];
        final featured = asList(featuredRaw is Map ? featuredRaw['packages'] : featuredRaw).map(asMap).where((m) => m['is_featured'] == true).toList();

        void buy(int tab) => openBuyPage(context, tab: tab);
        void open(String title, String path) =>
            Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DataPage(title: title, path: path)));

        final me = asMap(dash['member']);
        // Points are shown only while the programme is switched on in the admin panel.
        final loyalty = asMap(d['loyalty']);
        final loyaltyOn = loyalty['active'] == true;
        final friends = asMap(d['friends']);
        void openFriends() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const FriendPage())).then((_) => reload());
        void openLoyalty() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LoyaltyPage())).then((_) => reload());

        final blocks = <Widget>[
          _HeroPager(
            pages: [
              _membershipPage(sub, level, active.length, onNavigate, buy),
              _ptPage(ptList, buy, () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PrivateTrainingPage()))),
              _classPage(credits, onNavigate, buy),
            ],
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: MetricTile(label: 'Kunjungan\nbulan ini', value: '${stats['this_month'] ?? 0}', icon: Icons.login_rounded, color: brand)),
            const SizedBox(width: 10),
            Expanded(child: MetricTile(label: 'Streak\nhari', value: '${quick['current_streak'] ?? 0}', icon: Icons.local_fire_department_rounded, color: amber)),
            const SizedBox(width: 10),
            Expanded(child: MetricTile(label: 'Kelas\ndipesan', value: '${quick['total_classes_booked'] ?? 0}', icon: Icons.groups_2_rounded, color: violet)),
          ]),
          if (loyaltyOn) ...[const SizedBox(height: 12), LoyaltyCard(loyalty, onTap: openLoyalty)],
          if (friends['active'] == true) ...[const SizedBox(height: 12), FriendCard(friends, onTap: openFriends)],
          MemberBirthdayAlert(name: pick(me, ['name'], 'Member'), dob: me['date_of_birth']),
          SectionTitle('Kelas mendatang', trailing: PillLink('Lihat jadwal', onTap: () => onNavigate(1))),
          if (bookings.isEmpty)
            _NoClassBanner(onFind: () => onNavigate(1))
          else
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: bookings.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _ClassCard(bookings[i], accent: [brand, violet, cyan, emerald][i % 4]),
              ),
            ),
          const SectionTitle('Akses cepat'),
          QuickGrid(columns: MediaQuery.sizeOf(context).width >= Breakpoints.wide ? 8 : 4, items: [
            QuickAction('Check-in', Icons.qr_code_2_rounded, brand, () => onNavigate(2)),
            QuickAction('Beli paket', Icons.shopping_bag_rounded, emerald, () => buy(0)),
            QuickAction('Private\ntraining', Icons.sports_gymnastics, violet, () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PrivateTrainingPage()))),
            QuickAction('Program\nlatihan', Icons.fitness_center, amber, () => open('Program Latihan', '/member/workouts/programs')),
            QuickAction('Progres\ntubuh', Icons.monitor_weight_rounded, cyan, () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ProgressPage()))),
            QuickAction('Hasil\nasesmen', Icons.assignment_turned_in_rounded, emerald, () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AssessmentResultsPage()))),
            QuickAction('Cuti\nmembership', Icons.beach_access_rounded, const Color(0xFF0EA5E9), () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LeavePage()))),
            if (friends['active'] == true) QuickAction('Bawa\nteman', Icons.group_add_rounded, emerald, openFriends),
            if (loyaltyOn) QuickAction('Poin &\nvoucher', Icons.card_giftcard_rounded, violet, openLoyalty),
            QuickAction('Riwayat\nhadir', Icons.history_rounded, const Color(0xFF64748B), () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AttendanceHistoryPage()))),
          ]),
          if (featured.isNotEmpty) ...[
            SectionTitle('Paket unggulan', trailing: PillLink('Lihat semua', onTap: () => buy(0))),
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: featured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => FeaturedPackageTile(
                  data: featured[i],
                  onTap: () async {
                    final m = featured[i];
                    final product = Product(kind: ProductKind.membership, id: toNum(m['id']).toInt(), name: pick(m, ['name'], 'Paket'), price: toNum(m['price']), raw: m, subscribed: m['is_already_subscribed'] == true);
                    await showPaySheet(context, product);
                    reload();
                  },
                ),
              ),
            ),
          ],
          if (loyaltyOn && asList(loyalty['vouchers']).isNotEmpty) ...[
            SectionTitle('Tukar voucher', trailing: PillLink('Lihat semua', onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const VoucherShopPage())).then((_) => reload()))),
            VoucherSlider(loyalty, onChanged: reload),
          ],
        ];

        // The main banner runs edge to edge; every other block keeps the usual page margin.
        return pageList(padding: const EdgeInsets.only(bottom: 110), [
          // Main promo banner (managed in the admin panel). Without an active banner only the top margin remains.
          const PromoBanners(fullWidth: true, emptyGap: 18, overlap: 80),
          for (final block in blocks) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: block),
        ]);
      },
    );
  }
}

const _blue = [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)];
const _orange = [Color(0xFF7C2D12), Color(0xFFEA580C), Color(0xFFF59E0B)];
const _purple = [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFC026D3)];
const _green = [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)];
const _slate = [Color(0xFF0F172A), Color(0xFF334155), Color(0xFF64748B)];

class _HeroData {
  const _HeroData({
    required this.colors,
    required this.pills,
    required this.title,
    required this.subtitle,
    required this.buttons,
    this.ringValue,
    this.ringBig = '',
    this.ringSmall = '',
    this.onTap,
  });
  final List<Color> colors;
  final List<GlassPill> pills;
  final String title;
  final String subtitle;
  final List<GlassButton> buttons;
  final double? ringValue;
  final String ringBig;
  final String ringSmall;
  final VoidCallback? onTap;
}

_HeroData _membershipPage(Map<String, dynamic>? s, String level, int count, void Function(int) go, void Function(int) buy) {
  if (s == null) {
    return _HeroData(
      colors: _blue,
      pills: const [GlassPill('Membership', icon: Icons.card_membership_rounded)],
      title: 'Belum ada\nmembership aktif',
      subtitle: 'Pilih paket yang paling cocok untukmu.',
      buttons: [GlassButton(label: 'Lihat paket', icon: Icons.arrow_forward_rounded, onTap: () => buy(0), solid: true)],
      onTap: () => buy(0),
    );
  }
  final membership = asMap(s['membership']);
  final days = toNum(s['days_remaining']).toInt().clamp(0, 100000);
  final start = Fmt.parse(s['start_date']);
  final end = Fmt.parse(s['end_date']);
  var progress = 0.0;
  if (start != null && end != null && end.isAfter(start)) {
    progress = (DateTime.now().difference(start).inHours / end.difference(start).inHours).clamp(0.0, 1.0);
  }
  final soon = s['is_expiring_soon'] == true;
  return _HeroData(
    colors: soon ? _orange : _blue,
    pills: [
      GlassPill(soon ? 'Segera berakhir' : 'Membership aktif', icon: soon ? Icons.hourglass_bottom_rounded : Icons.verified_rounded),
      if (level.isNotEmpty) GlassPill(level, icon: Icons.workspace_premium_rounded),
      if (count > 1) GlassPill('$count paket'),
    ],
    title: pick(membership, ['name'], pick(s, ['membership_name'], 'Membership')),
    subtitle: 'Berlaku hingga ${Fmt.date(s['end_date'])}',
    ringValue: 1 - progress,
    ringBig: '$days',
    ringSmall: 'hari',
    buttons: [
      GlassButton(label: 'Check-in', icon: Icons.qr_code_2_rounded, onTap: () => go(2), solid: true),
      GlassButton(label: soon ? 'Perpanjang' : 'Detail', icon: soon ? Icons.autorenew : Icons.arrow_forward_rounded, onTap: () => go(3)),
    ],
    onTap: () => go(3),
  );
}

_HeroData _ptPage(List<Map<String, dynamic>> list, void Function(int) buy, VoidCallback detail) {
  final usable = list.where((p) {
    final status = str(p['status']).toLowerCase();
    return status.isEmpty || status == 'active';
  }).toList();
  if (usable.isEmpty) {
    return _HeroData(
      colors: _purple,
      pills: const [GlassPill('Private Training', icon: Icons.sports_gymnastics)],
      title: 'Belum ada paket\nprivate training',
      subtitle: 'Latihan 1-on-1 bersama trainer pilihanmu.',
      buttons: [GlassButton(label: 'Pilih paket', icon: Icons.arrow_forward_rounded, onTap: () => buy(1), solid: true)],
      onTap: () => buy(1),
    );
  }
  final p = usable.first;
  final pkg = asMap(p['package']);
  final left = toNum(p['sessions_remaining'] ?? p['remaining_sessions']).toInt();
  final total = toNum(p['sessions_total'] ?? p['total_sessions'] ?? pkg['sessions_count']).toInt();
  final trainer = pick(asMap(p['trainer']), ['name'], pick(p, ['trainer_name']));
  final until = str(p['end_date'] ?? p['expires_at']);
  return _HeroData(
    colors: _purple,
    pills: [
      const GlassPill('Private Training', icon: Icons.sports_gymnastics),
      if (usable.length > 1) GlassPill('${usable.length} paket'),
    ],
    title: pick(p, ['package_name'], pick(pkg, ['name'], 'Private Training')),
    subtitle: [if (trainer.isNotEmpty) 'Trainer $trainer', if (until.isNotEmpty) 'hingga ${Fmt.date(until)}'].join(' • '),
    ringValue: total > 0 ? left / total : 0,
    ringBig: '$left',
    ringSmall: 'sesi',
    buttons: [
      GlassButton(label: 'Detail sesi', icon: Icons.event_note_rounded, onTap: detail, solid: true),
      GlassButton(label: 'Tambah', icon: Icons.add_rounded, onTap: () => buy(1)),
    ],
    onTap: detail,
  );
}

_HeroData _classPage(Map<String, dynamic> c, void Function(int) go, void Function(int) buy) {
  final hasData = c['remaining_credits'] != null || c['total_credits'] != null;
  if (!hasData) {
    return _HeroData(
      colors: _green,
      pills: const [GlassPill('Paket Kelas', icon: Icons.confirmation_number_rounded)],
      title: 'Belum ada\nkredit kelas',
      subtitle: 'Beli paket kelas untuk ikut yoga, pilates, dan lainnya.',
      buttons: [GlassButton(label: 'Beli paket kelas', icon: Icons.arrow_forward_rounded, onTap: () => buy(2), solid: true)],
      onTap: () => buy(2),
    );
  }
  final left = toNum(c['remaining_credits']).toInt();
  final total = toNum(c['total_credits']).toInt();
  final pkg = asMap(c['package']);
  final until = str(c['end_date'] ?? c['expires_at'] ?? pkg['end_date']);
  return _HeroData(
    colors: left == 0 ? _slate : _green,
    pills: [GlassPill(left == 0 ? 'Kredit habis' : 'Paket Kelas', icon: Icons.confirmation_number_rounded)],
    title: pick(c, ['package_name'], pick(pkg, ['name'], 'Paket Kelas')),
    subtitle: until.isNotEmpty ? 'Berlaku hingga ${Fmt.date(until)}' : 'Sisa $left dari $total kredit',
    ringValue: total > 0 ? left / total : 0,
    ringBig: '$left',
    ringSmall: 'kredit',
    buttons: [
      GlassButton(label: 'Cari kelas', icon: Icons.search_rounded, onTap: () => go(1), solid: true),
      GlassButton(label: 'Tambah', icon: Icons.add_rounded, onTap: () => buy(2)),
    ],
    onTap: () => go(1),
  );
}

/// Swipeable hero cards (Membership, Private Training, Paket Kelas) with page dots.
class _HeroPager extends StatefulWidget {
  const _HeroPager({required this.pages});
  final List<_HeroData> pages;

  @override
  State<_HeroPager> createState() => _HeroPagerState();
}

class _HeroPagerState extends State<_HeroPager> {
  // Full width, the same as the promo banner above it.
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Wide enough: show all cards side by side instead of a swipeable pager.
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.wide + SideNav.width + 120;
    if (wide) {
      return SizedBox(
        height: 236,
        child: Row(children: [
          for (var i = 0; i < widget.pages.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(child: _HeroSlide(widget.pages[i])),
          ],
        ]),
      );
    }
    return Column(children: [
      SizedBox(
        height: 236,
        child: PageView.builder(
          controller: _controller,
          clipBehavior: Clip.none,
          itemCount: widget.pages.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => _HeroSlide(widget.pages[i]),
        ),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.pages.length; i++)
          GestureDetector(
            onTap: () => _controller.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 7,
              width: i == _page ? 24 : 7,
              decoration: BoxDecoration(color: i == _page ? brand : Theme.of(context).hintColor.withValues(alpha: .3), borderRadius: BorderRadius.circular(99)),
            ),
          ),
      ]),
    ]);
  }
}

class _HeroSlide extends StatelessWidget {
  const _HeroSlide(this.d);
  final _HeroData d;

  @override
  Widget build(BuildContext context) => HeroCard(
    colors: d.colors,
    onTap: d.onTap,
    child: Column(mainAxisSize: MainAxisSize.max, mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 6, children: d.pills),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.1, letterSpacing: -.4)),
            const SizedBox(height: 6),
            Text(d.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ]),
        ),
        if (d.ringValue != null) ...[
          const SizedBox(width: 12),
          Ring(
            value: d.ringValue!,
            size: 78,
            stroke: 7,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(d.ringBig, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1)),
              Text(d.ringSmall, style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ],
      ]),
      Wrap(spacing: 10, runSpacing: 8, children: d.buttons),
    ]),
  );
}

/// Empty state of "Kelas mendatang": picture on the left, invitation on the right.
class _NoClassBanner extends StatelessWidget {
  const _NoClassBanner({required this.onFind});
  final VoidCallback onFind;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).brightness == Brightness.dark ? Colors.black.withValues(alpha: .45) : const Color(0xFF1E3A8A).withValues(alpha: .16),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    // The whole card is the button.
    child: InkWell(
      onTap: onFind,
      child: IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Same colour as the picture's own background, so its brush edges blend in.
        Container(
          width: 138,
          color: const Color(0xFFF7F7F7),
          alignment: Alignment.center,
          child: Image.asset('assets/no_class_img.png', width: 138, height: 100, fit: BoxFit.cover),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 4, 20),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Belum ada kelas yang dipesan.', style: TextStyle(fontWeight: FontWeight.w800, height: 1.3)),
              const SizedBox(height: 2),
              Text('Pilih kelas favoritmu minggu ini.', style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
        // Shows the card can be tapped.
        Padding(padding: const EdgeInsets.only(right: 8), child: Icon(Icons.chevron_right_rounded, color: Theme.of(context).hintColor)),
      ]),
    ),
    ),
    ),
  );
}

class _ClassCard extends StatelessWidget {
  const _ClassCard(this.b, {required this.accent});
  final Map<String, dynamic> b;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final schedule = asMap(b['class_schedule']);
    final klass = asMap(schedule['gym_class']);
    final d = Fmt.parse(schedule['date']);
    final hint = Theme.of(context).hintColor;
    return SizedBox(
      width: 232,
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                Text(d == null ? '-' : '${d.day}', style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w900, height: 1)),
                Text(d == null ? '' : Fmt.date(schedule['date'], pattern: 'MMM').toUpperCase(), style: TextStyle(color: accent, fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
            ),
            const Spacer(),
            const StatusChip('booked'),
          ]),
          const Spacer(),
          Text(pick(klass, ['name'], pick(b, ['class_name'], 'Kelas')), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.schedule_rounded, size: 14, color: hint),
            const SizedBox(width: 4),
            Text(Fmt.time(schedule['start_time']), style: TextStyle(fontSize: 12.5, color: hint, fontWeight: FontWeight.w700)),
            if (pick(b, ['trainer_name']).isNotEmpty) ...[
              const SizedBox(width: 10),
              Icon(Icons.person_outline, size: 14, color: hint),
              const SizedBox(width: 3),
              Expanded(child: Text(pick(b, ['trainer_name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: hint))),
            ],
          ]),
        ]),
      ),
    );
  }
}
