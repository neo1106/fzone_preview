import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

// Building blocks shared by the employee request pages (leave, cash advance, overtime, reimbursement).

class StatBox extends StatelessWidget {
  const StatBox(this.label, this.value, {super.key});
  final String label;
  final Object value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
      FittedBox(fit: BoxFit.scaleDown, child: Text('$value', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900))),
    ]),
  );
}

class Tag extends StatelessWidget {
  const Tag(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11.5)),
  );
}

class PickChip extends StatelessWidget {
  const PickChip(this.label, {super.key, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    backgroundColor: brand.withValues(alpha: .07),
    selectedColor: brand,
    labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: selected ? Colors.white : null),
  );
}

class NoticeBox extends StatelessWidget {
  const NoticeBox(this.text, this.color, this.icon, {super.key});
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w700))),
    ]),
  );
}

/// A photo chosen for a request (kept in memory, works on web and phones).
class Proof {
  const Proof(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

/// Takes or picks a photo. Photos are resized so they stay well under the server's size limit.
class ProofField extends StatelessWidget {
  const ProofField({super.key, required this.value, required this.onChanged});
  final Proof? value;
  final ValueChanged<Proof?> onChanged;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      if (file != null) onChanged(Proof(await file.readAsBytes(), file.name));
    } catch (_) {
      if (context.mounted) toast(context, 'Foto tidak bisa diambil. Periksa izin kamera atau galeri.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (photo != null) ...[
        ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(photo.bytes, height: 160, fit: BoxFit.cover)),
        const SizedBox(height: 8),
      ],
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => _pick(context, ImageSource.camera), icon: const Icon(Icons.photo_camera_rounded, size: 18), label: const Text('Kamera'))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton.icon(onPressed: () => _pick(context, ImageSource.gallery), icon: const Icon(Icons.image_rounded, size: 18), label: const Text('Galeri'))),
        if (photo != null) IconButton(tooltip: 'Hapus foto', onPressed: () => onChanged(null), icon: const Icon(Icons.delete_outline_rounded, color: rose)),
      ]),
    ]);
  }
}

/// Opens a short-lived signed file link returned by the API.
Future<void> openSigned(BuildContext context, String path) async {
  final ok = await launchUrl(Uri.parse(AppConfig.apiBase).resolve(path), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Berkas tidak bisa dibuka.', error: true);
}

/// Shared frame of the request forms: header, scrolling fields, error and the send button.
class RequestSheet extends StatelessWidget {
  const RequestSheet({super.key, required this.icon, required this.title, required this.subtitle, required this.children, required this.onSend, required this.busy, this.error, this.sendLabel = 'Kirim pengajuan'});
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final VoidCallback? onSend;
  final bool busy;
  final String? error;
  final String sendLabel;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final hint = Theme.of(context).hintColor;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92 - mq.viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
            child: Row(children: [
              IconChip(icon, color: brand, size: 46, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  Text(subtitle, style: TextStyle(color: hint, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(tooltip: 'Tutup', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ...children,
                if (error != null) ...[const SizedBox(height: 12), NoticeBox(error!, rose, Icons.error_outline_rounded)],
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : onSend,
                icon: busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 19),
                label: Text(sendLabel),
                style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Small label above a form field.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 16),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Theme.of(context).hintColor)),
  );
}

/// Filled, borderless input used by the request forms.
InputDecoration softInput(String hint, {String? prefix}) => InputDecoration(
  hintText: hint,
  prefixText: prefix,
  counterText: '',
  isDense: true,
  filled: true,
  fillColor: brand.withValues(alpha: .05),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
);

/// Status of a request, same wording and colors on every page.
(String, Color) requestStatus(String status) => switch (status) {
  'pending' => ('Menunggu persetujuan', amber),
  'approved' => ('Disetujui', emerald),
  'rejected' => ('Ditolak', rose),
  'cancelled' => ('Dibatalkan', Colors.blueGrey),
  _ => (status, Colors.blueGrey),
};
