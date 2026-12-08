import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../member/pt_package_card.dart' show AvatarStack;
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/qr_card.dart' show QrInfoBox;

/// Members of the trainer's branch with a birthday today or soon.
class BirthdaysPage extends StatefulWidget {
  const BirthdaysPage({super.key, this.initialDays = 7});
  final int initialDays;

  @override
  State<BirthdaysPage> createState() => _BirthdaysPageState();
}

class _BirthdaysPageState extends State<BirthdaysPage> {
  late int _days = widget.initialDays;
  bool _mineOnly = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await Session.instance.api.get('/trainer/birthdays', query: {'days': _days});
    return asList(asMap(res['data'])['birthdays']).map(asMap).toList();
  }

  static String _when(Map<String, dynamic> b) {
    final days = toNum(b['days_until']).toInt();
    if (days == 0) return 'Hari ini';
    if (days == 1) return 'Besok';
    return Fmt.date(b['birthday'], pattern: 'EEEE, d MMM');
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Ulang tahun member',
    body: AsyncBody<List<Map<String, dynamic>>>(
      key: ValueKey(_days),
      load: _load,
      builder: (context, all, reload) {
        final list = _mineOnly ? all.where((b) => b['is_my_client'] == true).toList() : all;
        final today = list.where((b) => b['is_today'] == true).toList();
        final groups = <String, List<Map<String, dynamic>>>{};
        for (final b in list) {
          groups.putIfAbsent(str(b['birthday']), () => []).add(b);
        }
        final dates = groups.keys.toList()..sort();
        final hint = Theme.of(context).hintColor;

        return pageList([
          if (today.isNotEmpty) ...[
            HeroCard(
              colors: const [Color(0xFF9D174D), Color(0xFFDB2777), Color(0xFFF59E0B)],
              child: Row(children: [
                Container(
                  height: 56,
                  width: 56,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), shape: BoxShape.circle),
                  child: const Icon(Icons.cake_rounded, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${today.length} member berulang tahun hari ini', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, height: 1.15)),
                    const SizedBox(height: 10),
                    AvatarStack(trainers: [for (final b in today) {'name': b['name'], 'photo': b['photo']}], max: 5, size: 34, ring: const Color(0xFFDB2777)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 14),
          ],
          const QrInfoBox('Tombol Ucapkan tersedia pada hari ulang tahun member (maksimal sekali per member setiap tahun). Member yang ulang tahunnya belum tiba hanya menampilkan sisa harinya.'),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in const [(0, 'Hari ini'), (7, '7 hari'), (30, '30 hari')])
                Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(f.$2), selected: _days == f.$1, onSelected: (_) => setState(() => _days = f.$1))),
              FilterChip(
                avatar: const Icon(Icons.person_pin_rounded, size: 18),
                label: const Text('Klien saya'),
                selected: _mineOnly,
                onSelected: (v) => setState(() => _mineOnly = v),
              ),
            ]),
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Panel(child: EmptyBox(_days == 0 ? 'Tidak ada member yang berulang tahun hari ini.' : 'Tidak ada ulang tahun dalam $_days hari ke depan.', icon: Icons.cake_outlined)),
            )
          else
            for (final date in dates) ...[
              SectionTitle(_when(groups[date]!.first), trailing: Text('${groups[date]!.length} member', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: hint))),
              for (final b in groups[date]!) Padding(padding: const EdgeInsets.only(bottom: 8), child: _BirthdayTile(b, onSent: reload)),
            ],
        ]);
      },
    ),
  );
}

class _BirthdayTile extends StatelessWidget {
  const _BirthdayTile(this.b, {required this.onSent});
  final Map<String, dynamic> b;
  final Future<void> Function() onSent;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final today = b['is_today'] == true;
    final mine = b['is_my_client'] == true;
    final days = toNum(b['days_until']).toInt();
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: today ? const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFDB2777), Color(0xFFF59E0B)])) : null,
            child: Container(padding: const EdgeInsets.all(2), decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, shape: BoxShape.circle), child: Avatar(name: pick(b, ['name'], '?'), photo: b['photo'], size: 44)),
          ),
          if (today)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: const Color(0xFFDB2777), shape: BoxShape.circle, border: Border.all(color: Theme.of(context).cardTheme.color ?? Colors.white, width: 2)),
                child: const Icon(Icons.cake_rounded, size: 12, color: Colors.white),
              ),
            ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pick(b, ['name'], '-'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text('Berusia ${toNum(b['age']).toInt()} tahun${str(b['member_code']).isEmpty ? '' : ' • ${str(b['member_code'])}'}', style: TextStyle(fontSize: 12.5, color: hint)),
            if (mine) ...[
              const SizedBox(height: 4),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: violet.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                  child: const Text('Klien Anda', style: TextStyle(color: violet, fontWeight: FontWeight.w800, fontSize: 11)),
                ),
                if (str(b['phone']).isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.phone_rounded, size: 13, color: hint),
                  const SizedBox(width: 3),
                  Text(str(b['phone']), style: TextStyle(fontSize: 12, color: hint)),
                ],
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        if (!today)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: brand.withValues(alpha: .1), borderRadius: BorderRadius.circular(99)),
            child: Text('$days hari lagi', style: const TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 11.5)),
          )
        else if (b['wished'] == true)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: emerald.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.check_circle_rounded, color: emerald, size: 15),
              SizedBox(width: 5),
              Text('Terkirim', style: TextStyle(color: emerald, fontWeight: FontWeight.w800, fontSize: 11.5)),
            ]),
          )
        else
          FilledButton.icon(
            onPressed: () async {
              final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _WishSheet(member: b));
              if (sent == true) await onSent();
            },
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDB2777), minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
            icon: const Icon(Icons.card_giftcard_rounded, size: 17),
            label: const Text('Ucapkan'),
          ),
      ]),
    );
  }
}

/// Dashboard reminder: shown only when somebody has a birthday today.
class BirthdayBanner extends StatefulWidget {
  const BirthdayBanner({super.key});

  @override
  State<BirthdayBanner> createState() => _BirthdayBannerState();
}

class _BirthdayBannerState extends State<BirthdayBanner> {
  late final Future<List<Map<String, dynamic>>> _future = Session.instance.api
      .get('/trainer/birthdays', query: {'days': 0})
      .then((r) => asList(asMap(r['data'])['birthdays']).map(asMap).toList())
      .catchError((_) => <Map<String, dynamic>>[]);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snap) {
      final today = snap.data ?? const <Map<String, dynamic>>[];
      if (today.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BirthdaysPage(initialDays: 0))),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF9D174D), Color(0xFFDB2777), Color(0xFFF59E0B)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(children: [
              const Icon(Icons.cake_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${today.length} member berulang tahun hari ini', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    today.take(2).map((b) => pick(b, ['name']).split(' ').first).join(', ') + (today.length > 2 ? ' +${today.length - 2} lainnya' : ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    AvatarStack(trainers: [for (final b in today) {'name': b['name'], 'photo': b['photo']}], max: 4, size: 26, ring: const Color(0xFFDB2777)),
                    const Spacer(),
                    const GlassPill('Kirim ucapan', icon: Icons.card_giftcard_rounded),
                  ]),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ]),
          ),
        ),
      );
    },
  );
}

/// Compose and send a birthday wish to one member (shown in their app notifications).
class _WishSheet extends StatefulWidget {
  const _WishSheet({required this.member});
  final Map<String, dynamic> member;

  @override
  State<_WishSheet> createState() => _WishSheetState();
}

class _WishSheetState extends State<_WishSheet> {
  late final String _first = pick(widget.member, ['name'], 'Kak').split(' ').first;
  late final int _age = toNum(widget.member['age']).toInt();
  late final List<String> _templates = [
    'Selamat ulang tahun ke-$_age, $_first! 🎉 Semoga sehat selalu, bahagia, dan makin semangat latihannya.',
    'Happy birthday, $_first! 🎂 Terima kasih sudah konsisten berlatih. Semoga target kebugaranmu tercapai tahun ini!',
    'Selamat ulang tahun, $_first! 💪 Semoga panjang umur dan selalu sehat. Sampai bertemu di gym!',
  ];
  late final _text = TextEditingController(text: _templates.first);
  bool _busy = false;

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.isEmpty) {
      toast(context, 'Tulis ucapan terlebih dahulu.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Session.instance.api.post('/trainer/birthdays/${widget.member['id']}/wish', body: {'message': message});
      if (!mounted) return;
      toast(context, 'Ucapan terkirim ke ${pick(widget.member, ['name'])}.');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      toast(context, e.message, error: true);
      // Already sent (409) or no longer today: refresh the list so it shows the real state.
      if (e.statusCode == 409 || e.statusCode == 422) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(name: pick(widget.member, ['name'], '?'), photo: widget.member['photo'], size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kirim ucapan ulang tahun', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              Text('${pick(widget.member, ['name'])} • $_age tahun', style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _templates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ActionChip(label: Text('Contoh ${i + 1}'), onPressed: () => setState(() => _text.text = _templates[i])),
          ),
        ),
        const SizedBox(height: 10),
        TextField(controller: _text, maxLines: 5, maxLength: 500, decoration: const InputDecoration(hintText: 'Tulis ucapan…')),
        const SizedBox(height: 4),
        Text('Ucapan muncul di notifikasi aplikasi member dan dikirim sebagai push bila perangkatnya terdaftar. Hanya bisa sekali per tahun.', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor, height: 1.4)),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _send,
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDB2777)),
          icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)) : const Icon(Icons.send_rounded),
          label: const Text('Kirim ucapan'),
        ),
      ]),
    ),
  );
}
