import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/util.dart';
import 'kit.dart';
import 'modern.dart';

/// Check-in QR card shared by member and trainer: name, code, a large QR that renews itself,
/// a countdown bar and a "renew now" button. [buildPayload] produces the text encoded in the QR each time.
class RotatingQrCard extends StatefulWidget {
  const RotatingQrCard({super.key, required this.name, required this.code, required this.buildPayload, this.lifetime = 60});
  final String name;
  final String code;
  final String Function() buildPayload;
  final int lifetime;

  @override
  State<RotatingQrCard> createState() => _RotatingQrCardState();
}

class _RotatingQrCardState extends State<RotatingQrCard> {
  Timer? _timer;
  late int _left = widget.lifetime;
  late String _payload = widget.buildPayload();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _left--;
        if (_left <= 0) _renew();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _renew() {
    _left = widget.lifetime;
    _payload = widget.buildPayload();
  }

  @override
  Widget build(BuildContext context) => HeroCard(
    colors: const [Color(0xFF0B1B4D), Color(0xFF1D4ED8), Color(0xFF06B6D4)],
    child: Column(children: [
      Text(widget.name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
      const SizedBox(height: 4),
      Text(widget.code, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: QrImageView(data: _payload, size: 230, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
      ),
      const SizedBox(height: 16),
      SoftProgress(_left / widget.lifetime, height: 6),
      const SizedBox(height: 8),
      Text('Diperbarui otomatis dalam $_left detik', style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      GlassButton(label: 'Perbarui sekarang', icon: Icons.refresh_rounded, onTap: () => setState(_renew)),
    ]),
  );
}

/// Blue info box used under the QR card.
class QrInfoBox extends StatelessWidget {
  const QrInfoBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: brand.withValues(alpha: .08), borderRadius: BorderRadius.circular(16)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded, color: brand, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4))),
    ]),
  );
}

/// One attendance record (accepts the member and trainer field names).
class AttendanceTile extends StatelessWidget {
  const AttendanceTile(this.a, {super.key});
  final Map<String, dynamic> a;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final day = a['attendance_date'] ?? a['date'] ?? a['check_in_time'];
    final inTime = Fmt.time(a['check_in_time']);
    final outTime = Fmt.time(a['check_out_time']);
    final minutes = toNum(a['duration_minutes']).toInt();
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        const IconChip(Icons.login_rounded, color: brand, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Fmt.date(day, pattern: 'EEEE, d MMM yyyy'), style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('Masuk ${inTime.isEmpty ? '-' : inTime}${outTime.isEmpty ? '' : ' • Keluar $outTime'}${minutes > 0 ? ' • $minutes menit' : ''}', style: TextStyle(fontSize: 12.5, color: hint)),
          ]),
        ),
        if (str(a['status']).isNotEmpty) StatusChip(str(a['status'])),
      ]),
    );
  }
}
