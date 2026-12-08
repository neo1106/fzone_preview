import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api.dart';
import '../ui/splash.dart';
import 'auth_style.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  Future<void> _submit() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _error = 'Isi email/nomor HP dan kata sandi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.instance.login(_id.text, _pw.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _form(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
      decoration: authCard(context),
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Masuk ke akun Anda', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
          const SizedBox(height: 4),
          Text('Untuk member dan karyawan', style: TextStyle(color: hint, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 20),
          TextField(
            controller: _id,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            decoration: authField(context, 'Email atau nomor HP', Icons.person_outline_rounded),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pw,
            obscureText: _hide,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _submit(),
            decoration: authField(
              context,
              'Kata sandi',
              Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: _hide ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 21),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.error_outline_rounded, size: 18, color: Colors.red.shade600),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.w700, fontSize: 13))),
              ]),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: authButtonStyle,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: authNavy))
                : const Text('MASUK', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 2)),
          ),
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Belum punya akun?', style: TextStyle(color: hint, fontWeight: FontWeight.w600, fontSize: 13)),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegisterPage())),
              style: TextButton.styleFrom(foregroundColor: dark ? BrandWordmark.yellow : authBlue),
              child: const Text('Daftar', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: authNavy,
    body: SizedBox.expand(
      child: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: GymBackdrop())),
        SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            // Short screens (or an open keyboard) get a smaller header so the form stays in view.
            final compact = box.maxHeight < 680;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(height: compact ? 16 : 28),
                      Center(child: BrandMark(size: compact ? 68 : 92)),
                      SizedBox(height: compact ? 10 : 18),
                      BrandWordmark(fontSize: compact ? 26 : 34),
                      const SizedBox(height: 6),
                      const Text('LATIH  •  TUMBUH  •  KONSISTEN', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
                      SizedBox(height: compact ? 18 : 30),
                      _form(context),
                      const SizedBox(height: 18),
                      FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (context, snap) {
                          final info = snap.data;
                          final version = info == null ? '' : ' • v${info.version}${info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})'}';
                          return Text('Flex Zone Gym$version', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white38, fontSize: 11.5, fontWeight: FontWeight.w700));
                        },
                      ),
                      SizedBox(height: compact ? 12 : 24),
                    ]),
                  ),
                ),
              ),
            );
          }),
        ),
      ]),
    ),
  );
}
