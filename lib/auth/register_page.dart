import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../ui/splash.dart';
import 'auth_style.dart';

/// Member self-registration. On success the member is signed in straight away.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final _address = TextEditingController();
  final _emName = TextEditingController();
  final _emPhone = TextEditingController();
  final _referral = TextEditingController();
  final _friend = TextEditingController();
  DateTime? _dob;
  String? _gender;
  bool _hide = true;
  bool _genderMissing = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _pw, _pw2, _address, _emName, _emPhone, _referral, _friend]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, [String label = 'Kolom ini']) => (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null;

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 5, 12, 31),
      helpText: 'Tanggal lahir',
    );
    if (picked != null) setState(() => _dob = picked);
  }

  /// The server answers in English; show the common cases in Indonesian.
  String _friendly(ApiException e) {
    switch (e.body?['error_code']) {
      case 'EMAIL_ALREADY_REGISTERED':
        return 'Email sudah terdaftar. Silakan masuk atau gunakan email lain.';
      case 'PHONE_ALREADY_REGISTERED':
        return 'Nomor HP sudah terdaftar. Silakan masuk atau gunakan nomor lain.';
    }
    return e.message;
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    final ok = _form.currentState!.validate();
    final missing = _dob == null || _gender == null;
    setState(() => _genderMissing = missing);
    if (!ok || missing) return;
    setState(() => _busy = true);
    try {
      await Session.instance.api.post('/auth/member/register', body: {
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'password': _pw.text,
        'password_confirmation': _pw2.text,
        'date_of_birth': DateFormat('yyyy-MM-dd').format(_dob!),
        'gender': _gender,
        'address': _address.text.trim(),
        'emergency_contact_name': _emName.text.trim(),
        'emergency_contact_phone': _emPhone.text.trim(),
        if (_referral.text.trim().isNotEmpty) 'referral_code': _referral.text.trim(),
        if (_friend.text.trim().isNotEmpty) 'friend_code': _friend.text.trim().toUpperCase(),
      }, logoutOnUnauthorized: false);
      await Session.instance.login(_email.text.trim(), _pw.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _dec(String label, IconData icon, {Widget? suffix, String? hintText}) => authField(context, label, icon, suffix: suffix, hintText: hintText);

  /// Selection colour: the logo blue, or the yellow on dark backgrounds.
  Color get _accent => Theme.of(context).brightness == Brightness.dark ? BrandWordmark.yellow : authBlue;

  /// 0..4 rough strength: length, mixed case, digit, symbol.
  int _strength(String v) {
    var n = 0;
    if (v.length >= 6) n++;
    if (v.length >= 10) n++;
    if (RegExp(r'[a-z]').hasMatch(v) && RegExp(r'[A-Z]').hasMatch(v)) n++;
    if (RegExp(r'\d').hasMatch(v) && RegExp(r'[^A-Za-z0-9]').hasMatch(v)) n++;
    return n;
  }

  Widget _genderTile(String value, String label, IconData icon) {
    final sel = _gender == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() { _gender = value; _genderMissing = false; }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: sel
                ? _accent.withValues(alpha: .1)
                : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF0F1B36) : const Color(0xFFF4F6FB)),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sel ? _accent : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF223055) : const Color(0xFFE3E8F3)), width: sel ? 2 : 1),
          ),
          child: Column(children: [
            Icon(icon, size: 28, color: sel ? _accent : Theme.of(context).hintColor),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: sel ? _accent : null)),
          ]),
        ),
      ),
    );
  }

  Widget _group(IconData icon, String title, String subtitle, List<Widget> children) => Container(
    padding: const EdgeInsets.all(20),
    decoration: authCard(context),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: _accent.withValues(alpha: .11), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: _accent, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text(subtitle, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
          ]),
        ),
      ]),
      const SizedBox(height: 18),
      ...children,
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
        final st = _strength(_pw.text);
        const labels = ['Terlalu pendek', 'Lemah', 'Cukup', 'Kuat', 'Sangat kuat'];
        final colors = [Colors.grey, Colors.red, Colors.orange, Colors.lightGreen, Colors.green];
    return Scaffold(
      backgroundColor: authNavy,
      body: SizedBox.expand(
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: GymBackdrop())),
          SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), tooltip: 'Kembali'),
                    const Spacer(),
                    const BrandWordmark(fontSize: 18),
                  ]),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    child: Form(
                      key: _form,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const Row(children: [
                          BrandMark(size: 58),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Daftar member', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.4)),
                              SizedBox(height: 2),
                              Text('Buat akun member baru', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 13)),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        _group(Icons.person_outline, 'Data diri', 'Informasi dasar akun Anda', [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: _dec('Nama lengkap', Icons.person_outline),
            validator: (v) => _required(v, 'Nama'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: _dec('Email', Icons.mail_outline),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return 'Email wajib diisi';
              return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Format email tidak valid';
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: _dec('Nomor HP', Icons.phone_outlined),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 9 ? 'Nomor HP tidak valid' : null,
          ),
                          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _pickDob,
            child: InputDecorator(
              decoration: _dec('Tanggal lahir', Icons.cake_outlined).copyWith(errorText: _genderMissing && _dob == null ? 'Pilih tanggal lahir' : null),
              child: Text(_dob == null ? 'Pilih tanggal' : DateFormat('d MMMM yyyy', 'id_ID').format(_dob!), style: TextStyle(color: _dob == null ? hint : null)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Jenis kelamin', style: TextStyle(fontWeight: FontWeight.w700, color: hint, fontSize: 13)),
          const SizedBox(height: 8),
          Row(children: [
            _genderTile('male', 'Pria', Icons.male_rounded),
            const SizedBox(width: 12),
            _genderTile('female', 'Wanita', Icons.female_rounded),
          ]),
          if (_genderMissing && _gender == null)
            Padding(padding: const EdgeInsets.only(top: 6, left: 4), child: Text('Pilih jenis kelamin', style: TextStyle(color: Colors.red.shade700, fontSize: 12))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _address,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            autofillHints: const [AutofillHints.fullStreetAddress],
            decoration: _dec('Alamat', Icons.home_outlined),
            validator: (v) => _required(v, 'Alamat'),
          ),
                        ]),
                        const SizedBox(height: 16),
                        _group(Icons.health_and_safety_outlined, 'Kontak darurat', 'Dihubungi bila terjadi sesuatu saat latihan', [
          TextFormField(
            controller: _emName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _dec('Nama kontak darurat', Icons.contact_emergency_outlined),
            validator: (v) => _required(v, 'Nama kontak darurat'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emPhone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            decoration: _dec('Nomor HP kontak darurat', Icons.phone_in_talk_outlined),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 9 ? 'Nomor HP tidak valid' : null,
          ),
                        ]),
                        const SizedBox(height: 16),
                        _group(Icons.lock_outline, 'Keamanan akun', 'Lindungi akun dengan kata sandi', [
          TextFormField(
            controller: _pw,
            obscureText: _hide,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            decoration: _dec('Kata sandi', Icons.lock_outline,
                suffix: IconButton(icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _hide = !_hide))),
            validator: (v) => (v ?? '').length < 6 ? 'Minimal 6 karakter' : null,
          ),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: i == 3 ? 0 : 5),
                  decoration: BoxDecoration(color: i < st ? colors[st] : Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(3)),
                ),
              ),
            const SizedBox(width: 10),
            Text(_pw.text.isEmpty ? 'Min. 6 karakter' : labels[st], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _pw.text.isEmpty ? hint : colors[st])),
          ]),
          const SizedBox(height: 14),
          TextFormField(
            controller: _pw2,
            obscureText: _hide,
            textInputAction: TextInputAction.next,
            decoration: _dec('Ulangi kata sandi', Icons.lock_reset_outlined),
            validator: (v) => v != _pw.text ? 'Kata sandi tidak sama' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _friend,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.characters,
            decoration: _dec('Kode teman (opsional, mis. TMN-ABC123)', Icons.group_add_outlined),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _referral,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
            onFieldSubmitted: (_) => _submit(),
            decoration: _dec('Kode referral staff (opsional)', Icons.badge_outlined),
          ),
                        ]),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(14)),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Icon(Icons.error_outline, size: 18, color: Colors.red.shade700),
                              const SizedBox(width: 8),
                              Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600))),
                            ]),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          style: authButtonStyle,
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: authNavy))
                              : const Text('DAFTAR', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 2)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          ),
        ]),
      ),
    );
  }
}
