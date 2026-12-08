import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';
import '../ui/qr_card.dart';

/// The trainer's own attendance QR. The gym's scanner reads the staff code at the start of the text,
/// so the QR is drawn here as `{staff_code}-{mmddyyyy}-{random}` and renewed every 60 seconds,
/// the same format the web page uses.
class TrainerCheckinQrPage extends StatefulWidget {
  const TrainerCheckinQrPage({super.key});

  @override
  State<TrainerCheckinQrPage> createState() => _TrainerCheckinQrPageState();
}

class _TrainerCheckinQrPageState extends State<TrainerCheckinQrPage> {
  final _random = Random();
  String _staffCode = '';
  String _name = '';
  String? _error;
  bool _loading = true;
  List<Map<String, dynamic>> _recent = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = Session.instance.api;
      final res = await api.get('${Session.instance.prefix}/attendance/qr-code');
      final data = asMap(res['data']);
      final recent = await api.get('${Session.instance.prefix}/attendance/recent').catchError((_) => <String, dynamic>{});
      _staffCode = pick(data, ['staff_code']);
      _name = pick(data, ['trainer_name'], Session.instance.name);
      _recent = asList(asMap(recent['data'])['attendances']).map(asMap).toList();
      if (_staffCode.isEmpty) throw ApiException('Kode staff tidak tersedia untuk akun ini.');
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'QR Check-in',
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? ErrorBox(_error!, onRetry: _load)
            : RefreshIndicator(onRefresh: _load, child: _content(context)),
  );

  Widget _content(BuildContext context) {
    return pageList([
      RotatingQrCard(
        name: _name,
        code: _staffCode,
        buildPayload: () => '$_staffCode-${DateFormat('MMddyyyy').format(DateTime.now())}-${_random.nextInt(1000)}',
      ),
      const SizedBox(height: 14),
      const QrInfoBox('Tunjukkan QR ini ke scanner di gym untuk absen masuk. Scan lagi saat pulang untuk absen keluar.'),
      const SectionTitle('Presensi terakhir'),
      if (_recent.isEmpty)
        const Panel(child: EmptyBox('Belum ada presensi.', icon: Icons.history_rounded))
      else
        for (final a in _recent) Padding(padding: const EdgeInsets.only(bottom: 8), child: AttendanceTile(a)),
    ]);
  }
}
