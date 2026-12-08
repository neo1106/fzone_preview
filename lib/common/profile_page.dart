import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/responsive.dart';

/// Shared by member and trainer: profile, edit, change password, logout.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return AsyncBody<Map<String, dynamic>>(
      load: () async {
        final res = await s.api.get('${s.prefix}/profile');
        final data = asMap(res['data']);
        Map<String, dynamic> profile;
        if (data['trainer'] is Map && data['user'] is Map) {
          // Trainer API returns {user: {name, email, phone, avatar...}, trainer: {..., branch}}: merge into one flat map.
          final u = asMap(data['user']);
          final t = asMap(data['trainer']);
          profile = {
            ...u,
            ...t,
            'photo_url': u['avatar'],
            'gym_branch': t['branch'],
          };
        } else {
          profile = asMap(data['member'] ?? data['trainer'] ?? data['user'] ?? data);
        }
        await s.updateUser({
          'name': profile['name'],
          'phone': profile['phone'],
          'photo': profile['photo_url'] ?? profile['photo'],
        });
        return profile;
      },
      builder: (context, p, reload) {
        final name = pick(p, ['name'], s.name);
        final level = asMap(p['member_level']);
        final specs = _names(p['specializations']);
        final certs = _names(p['certifications']);
        final services = <String>{
          for (final v in _names(p['services']))
            ...switch (v) {
              'both' => ['Private Training', 'Kelas'],
              'private_training' => ['Private Training'],
              'class_only' => ['Kelas'],
              _ => [v],
            },
        }.toList();
        final bio = pick(p, ['bio']);
        final branch = asMap(p['gym_branch']);
        final joined = Fmt.date(p['created_at']);
        return NarrowPage(child: pageList([
          Panel(
            child: Row(children: [
              Avatar(name: name, photo: p['photo_url'] ?? p['photo'] ?? s.user['photo'], size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  if (pick(p, ['member_code', 'trainer_code']).isNotEmpty)
                    Text(pick(p, ['member_code', 'trainer_code']), style: TextStyle(color: Theme.of(context).hintColor)),
                  if (str(level['name']).isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: brand.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                      child: Text('Level ${level['name']}', style: const TextStyle(color: brand, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
          if (specs.isNotEmpty || certs.isNotEmpty || services.isNotEmpty || bio.isNotEmpty) ...[
            const SectionTitle('Tentang'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (bio.isNotEmpty) Text(bio, style: const TextStyle(height: 1.4)),
                if (specs.isNotEmpty) _chips('Spesialisasi', specs),
                if (certs.isNotEmpty) _chips('Sertifikasi', certs),
                if (services.isNotEmpty) _chips('Layanan', services),
              ]),
            ),
          ],
          const SectionTitle('Kontak'),
          Panel(
            child: Column(children: [
              _row(Icons.email_outlined, 'Email', pick(p, ['email'], '-')),
              _row(Icons.phone_outlined, 'Telepon', pick(p, ['phone'], '-')),
              _row(Icons.store_outlined, 'Cabang', str(branch['name'], str(p['gym_branch'], '-'))),
              if (str(branch['address']).isNotEmpty) _row(Icons.place_outlined, 'Alamat', str(branch['address'])),
              if (str(p['created_at']).isNotEmpty) _row(Icons.event_outlined, 'Bergabung', joined),
            ]),
          ),
          const SectionTitle('Akun'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Ubah profil'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final changed = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _EditSheet(profile: p),
                  );
                  if (changed == true) reload();
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_reset_outlined),
                title: const Text('Ubah kata sandi'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const _PasswordSheet(),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.logout, color: Colors.red.shade600),
                title: Text('Keluar', style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.w700)),
                onTap: () async {
                  if (await confirm(context, 'Keluar?', 'Anda akan keluar dari akun ini.', action: 'Keluar')) {
                    await s.logout();
                  }
                },
              ),
            ]),
          ),
          if (s.role == UserRole.member) ...[
            const SizedBox(height: 18),
            Center(
              child: TextButton.icon(
                onPressed: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _DeleteAccountSheet()),
                style: TextButton.styleFrom(foregroundColor: Colors.red.shade600),
                icon: const Icon(Icons.delete_forever_outlined, size: 20),
                label: const Text('Hapus akun', style: TextStyle(fontWeight: FontWeight.w800, decoration: TextDecoration.underline)),
              ),
            ),
          ],
        ]));
      },
    );
  }

  static List<String> _names(dynamic v) {
    if (v is! List) return const [];
    return v
        .map((e) => e is Map ? pick(e.cast<String, dynamic>(), ['name', 'certification_name', 'title']) : str(e))
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Widget _chips(String label, List<String> items) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final i in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: brand.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
            child: Text(i, style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
      ]),
    ]),
  );

  Widget _row(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Icon(icon, size: 20, color: brand),
      const SizedBox(width: 12),
      SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 12.5))),
      Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))),
    ]),
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 16),
      ...children,
    ]),
  );
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _name = TextEditingController(text: str(widget.profile['name']));
  late final _phone = TextEditingController(text: str(widget.profile['phone']));
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final s = Session.instance;
    final ok = await runAction(
      context,
      () => s.api.put('${s.prefix}/profile', body: {'name': _name.text.trim(), 'phone': _phone.text.trim()}),
      success: 'Profil diperbarui.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(title: 'Ubah profil', children: [
    TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nama')),
    const SizedBox(height: 12),
    TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telepon')),
    const SizedBox(height: 16),
    FilledButton(onPressed: _busy ? null : _save, child: const Text('Simpan')),
  ]);
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  Future<void> _save() async {
    if (_next.text.length < 8) {
      toast(context, 'Kata sandi baru minimal 8 karakter.', error: true);
      return;
    }
    setState(() => _busy = true);
    final s = Session.instance;
    final path = s.role == UserRole.member ? '/auth/member/change-password' : '${s.prefix}/profile/change-password';
    final ok = await runAction(
      context,
      () => s.api.post(path, body: {
        'current_password': _current.text,
        'password': _next.text,
        'new_password': _next.text,
        'password_confirmation': _confirm.text,
        'new_password_confirmation': _confirm.text,
      }),
      success: 'Kata sandi diubah.',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(title: 'Ubah kata sandi', children: [
    TextField(controller: _current, obscureText: true, decoration: const InputDecoration(labelText: 'Kata sandi saat ini')),
    const SizedBox(height: 12),
    TextField(controller: _next, obscureText: true, decoration: const InputDecoration(labelText: 'Kata sandi baru')),
    const SizedBox(height: 12),
    TextField(controller: _confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Ulangi kata sandi baru')),
    const SizedBox(height: 16),
    FilledButton(onPressed: _busy ? null : _save, child: const Text('Simpan')),
  ]);
}

/// Permanent account deletion (required by Google Play). Asks for the password and the word DELETE.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  bool get _ready => _password.text.isNotEmpty && _confirm.text.trim() == 'DELETE';

  Future<void> _delete() async {
    setState(() => _busy = true);
    final s = Session.instance;
    final ok = await runAction(context, () => s.api.delete('/member/profile', body: {'password': _password.text, 'confirmation': 'DELETE'}));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok != null) {
      Navigator.pop(context);
      // The token is already revoked server side; clear the local session and return to the login page.
      await s.logout(remote: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final red = Colors.red.shade600;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.warning_amber_rounded, color: red, size: 28),
            const SizedBox(width: 10),
            const Expanded(child: Text('Hapus akun', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: red.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
            child: const Text(
              'Tindakan ini permanen dan tidak bisa dibatalkan.\n\n'
              '• Data pribadi Anda (nama, email, telepon, foto, alamat) dihapus atau dianonimkan.\n'
              '• Akun dinonaktifkan dan Anda langsung keluar dari semua perangkat.\n'
              '• Membership aktif tidak bisa dipakai lagi dan tidak dapat dipulihkan.\n'
              '• Catatan transaksi tetap disimpan tanpa identitas untuk keperluan pembukuan gym.',
              style: TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: _hide,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Kata sandi',
              suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _hide = !_hide)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirm,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Ketik DELETE untuk konfirmasi'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || !_ready ? null : _delete,
            style: FilledButton.styleFrom(backgroundColor: red),
            child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Hapus akun saya permanen'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Batal')),
        ]),
      ),
    );
  }
}
