import 'dart:math';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/responsive.dart';
import '../ui/qr_card.dart';

/// Member check-in QR (same design as the trainer's): `{member_code}-{unix time}-{random}`,
/// renewed every 60 seconds, plus the latest attendance.
class QrPage extends StatelessWidget {
  const QrPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = Session.instance.api;
    final random = Random();
    return AsyncBody<Map<String, dynamic>>(
      load: () async {
        final qr = await api.get('/member/profile/qr-code');
        final hist = await api.get('/member/attendance/recent').catchError((_) => <String, dynamic>{});
        return {'qr': asMap(qr['data']), 'recent': asList(hist['data'])};
      },
      builder: (context, d, reload) {
        final qr = asMap(d['qr']);
        final code = pick(qr, ['member_code'], str(Session.instance.user['member_code']));
        final name = pick(qr, ['member_name'], Session.instance.name);
        final recent = (d['recent'] as List).map(asMap).toList();
        return NarrowPage(child: pageList([
          if (code.isEmpty)
            const Panel(child: EmptyBox('Kode member belum tersedia untuk akun ini.', icon: Icons.qr_code_2_rounded))
          else
            RotatingQrCard(
              name: name,
              code: code,
              buildPayload: () => '$code-${DateTime.now().millisecondsSinceEpoch ~/ 1000}-${random.nextInt(999) + 1}',
            ),
          const SizedBox(height: 14),
          const QrInfoBox('Tunjukkan QR ini ke petugas atau scanner di gym untuk check-in, dan ke trainer saat mengikuti kelas atau private training.'),
          const SectionTitle('Kehadiran terakhir'),
          if (recent.isEmpty)
            const Panel(child: EmptyBox('Belum ada riwayat kehadiran.', icon: Icons.history))
          else
            for (final a in recent) Padding(padding: const EdgeInsets.only(bottom: 8), child: AttendanceTile(a)),
        ]));
      },
    );
  }
}
