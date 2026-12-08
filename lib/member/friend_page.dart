import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import 'loyalty_page.dart';

/// Home card, shown only while the friend programme is active.
class FriendCard extends StatelessWidget {
  const FriendCard(this.data, {super.key, required this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final target = toNum(data['target']).toInt();
    final progress = toNum(data['progress']).toInt();
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF059669)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Row(children: [
              const Icon(Icons.group_add_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bawa $target teman, dapat voucher', style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: target == 0 ? 0 : progress / target, minHeight: 6, color: const Color(0xFFFBBF24), backgroundColor: Colors.white24),
                  ),
                  const SizedBox(height: 4),
                  Text('$progress dari $target teman', style: const TextStyle(color: Colors.white70, fontSize: 12)),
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

/// Member invites friends (separate from staff referral): own code, progress towards the reward and the friends list.
class FriendPage extends StatelessWidget {
  const FriendPage({super.key});

  Future<Map<String, dynamic>> _load() async => asMap((await Session.instance.api.get('/member/friends'))['data']);

  String _message(Map<String, dynamic> d) => 'Yuk latihan bareng di FlexZone! Daftar di aplikasi dan isi kode teman saya: ${d['code']}';

  void _copy(BuildContext context, String text, String done) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _whatsapp(BuildContext context, Map<String, dynamic> d) async {
    final ok = await launchUrl(Uri.https('wa.me', '/', {'text': _message(d)}), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) _copy(context, _message(d), 'WhatsApp tidak bisa dibuka. Pesan ajakan disalin.');
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Bawa Teman',
    body: AsyncBody<Map<String, dynamic>>(
      load: _load,
      builder: (context, d, reload) {
        if (d['active'] != true) return pageList([const Panel(child: Text('Program bawa teman sedang tidak aktif.'))]);
        final target = toNum(d['target']).toInt();
        final progress = toNum(d['progress']).toInt();
        final voucher = asMap(d['voucher']);
        final friends = asList(d['friends']).map(asMap).toList();
        final rewards = asList(d['rewards']).map(asMap).toList();
        final reward = voucher.isEmpty ? 'voucher hadiah' : '${voucher['name']}';
        final headline = d['finished'] == true
            ? 'Hadiah sudah kamu dapatkan'
            : progress >= target
            ? 'Hadiah sedang disiapkan'
            : '${target - progress} teman lagi untuk $reward';

        return pageList([
          HeroCard(
            colors: const [Color(0xFF064E3B), Color(0xFF059669), Color(0xFF2DD4BF)],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 6, children: [
                const GlassPill('Bawa teman', icon: Icons.group_add_rounded),
                GlassPill('$target teman = 1 hadiah', icon: Icons.card_giftcard_rounded),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: Text(headline, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.2)),
                ),
                const SizedBox(width: 12),
                Ring(
                  value: target == 0 ? 0 : progress / target,
                  size: 84,
                  stroke: 8,
                  child: Text('$progress/$target', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ),
              ]),
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 8, children: [
                GlassButton(label: 'Ajak via WhatsApp', icon: Icons.send_rounded, onTap: () => _whatsapp(context, d), solid: true),
                GlassButton(label: 'Salin pesan', icon: Icons.copy_rounded, onTap: () => _copy(context, _message(d), 'Pesan ajakan disalin.')),
              ]),
            ]),
          ),
          const SectionTitle('Kode teman saya'),
          Panel(
            child: Row(children: [
              Expanded(child: SelectableText('${d['code']}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2))),
              IconButton(onPressed: () => _copy(context, '${d['code']}', 'Kode disalin.'), icon: const Icon(Icons.copy_rounded), tooltip: 'Salin kode'),
            ]),
          ),
          const SectionTitle('Cara dapat hadiah'),
          const Panel(
            child: Column(children: [
              _Step('1', 'Bagikan kodemu ke teman yang belum pernah jadi member.'),
              _Step('2', 'Teman mendaftar di aplikasi dan mengisi "Kode teman".'),
              _Step('3', 'Teman dihitung setelah membeli paket.'),
            ]),
          ),
          if (rewards.isNotEmpty) ...[
            const SectionTitle('Hadiah saya'),
            for (final r in rewards)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: Row(children: [
                    const IconChip(Icons.card_giftcard_rounded, color: emerald),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${r['status_label']}', style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                    if (r['status'] == 'issued')
                      FilledButton(
                        onPressed: () => showVoucherCode(context, r),
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 16)),
                        child: const Text('Pakai'),
                      ),
                  ]),
                ),
              ),
          ],
          SectionTitle('Teman saya (${friends.length})'),
          if (friends.isEmpty)
            const Panel(child: EmptyBox('Belum ada teman yang mendaftar.', icon: Icons.group_outlined))
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(children: [
                for (final f in friends)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      IconChip(f['qualified'] == true ? Icons.check_rounded : Icons.hourglass_empty_rounded, color: f['qualified'] == true ? emerald : amber),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text(f['qualified'] == true ? 'Dihitung' : 'Belum membeli', style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
              ]),
            ),
        ]);
      },
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);
  final String number;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CircleAvatar(radius: 12, backgroundColor: emerald, child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900))),
      const SizedBox(width: 12),
      Expanded(child: Text(text)),
    ]),
  );
}
