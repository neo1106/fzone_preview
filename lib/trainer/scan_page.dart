import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/api.dart';
import '../core/util.dart';
import '../ui/kit.dart';
import '../ui/modern.dart';

/// Scan a member's QR code to start their private training session today, or to check them in
/// to (and out of) a class this trainer teaches. A typed member code works as a fallback.
class ScanAttendancePage extends StatefulWidget {
  const ScanAttendancePage({super.key});

  @override
  State<ScanAttendancePage> createState() => _ScanAttendancePageState();
}

class _ScanAttendancePageState extends State<ScanAttendancePage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  final _manual = TextEditingController();
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);
  bool _busy = false;
  bool _torch = false;
  Color _frameColor = Colors.white;
  Timer? _frameTimer;
  String _lastCode = '';
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  Map<String, dynamic>? _result;
  String? _error;

  static const _actions = {
    'session_started': 'Sesi dimulai',
    'already_started': 'Sesi sudah berjalan',
    'checked_in': 'Check-in berhasil',
    'checked_out': 'Check-out berhasil',
    'already_done': 'Sudah selesai',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Release the camera while the app is in the background and take it back afterwards.
  /// This also picks the camera up again when the user returns from Settings after granting access.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      _startCamera();
    } else if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _controller.stop().catchError((_) {});
    }
  }

  Future<void> _startCamera() async {
    try {
      await _controller.start();
    } catch (_) {
      // Already running, or access is still refused: the error view explains what to do.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _frameTimer?.cancel();
    _anim.dispose();
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  /// Colours the aiming frame for a moment (green = ok, red = refused), then back to white.
  void _flash(Color color) {
    _frameTimer?.cancel();
    setState(() => _frameColor = color);
    _frameTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _frameColor = Colors.white);
    });
  }

  Future<void> _submit(String code) async {
    code = code.trim();
    if (code.isEmpty || _busy) return;
    // Ignore the same code re-detected right away while the camera keeps looking at it.
    if (code == _lastCode && DateTime.now().difference(_lastAt) < const Duration(seconds: 4)) return;
    _lastCode = code;
    _lastAt = DateTime.now();

    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await Session.instance.api.post('/trainer/sessions/scan-attendance', body: {'qr_code': code});
      if (!mounted) return;
      setState(() => _result = {...asMap(res['data']), '_message': str(res['message'])});
      _flash(emerald);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      _flash(rose);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _typeCode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Ketik kode member', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(
            controller: _manual,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (v) => Navigator.pop(context, v),
            decoration: const InputDecoration(hintText: 'Contoh: FZ001900718', prefixIcon: Icon(Icons.badge_outlined)),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => Navigator.pop(context, _manual.text), child: const Text('Cek')),
        ]),
      ),
    );
    if (code != null && code.trim().isNotEmpty) {
      _lastCode = ''; // an explicit entry is always processed
      _submit(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan member'),
        actions: [
          IconButton(
            tooltip: 'Lampu',
            icon: Icon(_torch ? Icons.flash_on_rounded : Icons.flash_off_rounded),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torch = !_torch);
            },
          ),
          IconButton(tooltip: 'Ganti kamera', icon: const Icon(Icons.cameraswitch_rounded), onPressed: () => _controller.switchCamera()),
          const SizedBox(width: 4),
        ],
      ),
      // The camera fills everything below the app bar.
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _controller,
          fit: BoxFit.cover,
          onDetect: (capture) {
            final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (value != null) _submit(value);
          },
          errorBuilder: (context, error) => _CameraProblem(error: error, onRetry: _startCamera, onType: _typeCode),
        ),
        // Dimmed surround, aiming frame with corner brackets and a moving scan line.
        IgnorePointer(
          child: CustomPaint(painter: _ScanPainter(animation: _anim, color: _frameColor, busy: _busy)),
        ),
        // Status badge sitting on the frame.
        IgnorePointer(
          child: LayoutBuilder(builder: (context, c) {
            final f = _ScanPainter.frameRect(Size(c.maxWidth, c.maxHeight));
            return Stack(children: [
              Positioned(
                left: f.left,
                top: f.bottom + 14,
                width: f.width,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _busy ? 1 : 0,
                  child: const Center(child: GlassPill('Memproses…', icon: Icons.sync_rounded)),
                ),
              ),
            ]);
          }),
        ),
        // Bottom glass panel: hint, result and manual entry.
        Align(
          alignment: Alignment.bottomCenter,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                width: double.infinity,
                color: Colors.black.withValues(alpha: .55),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            alignment: Alignment.topCenter,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: _result != null
                                  ? Padding(key: ValueKey(_result.hashCode), padding: const EdgeInsets.only(bottom: 12), child: _ResultCard(result: _result!, label: _actions[str(_result!['action'])] ?? 'Berhasil', onClose: () => setState(() => _result = null)))
                                  : _error != null
                                      ? Padding(key: ValueKey(_error), padding: const EdgeInsets.only(bottom: 12), child: _ErrorCard(message: _error!, onClose: () => setState(() => _error = null)))
                                      : const Padding(key: ValueKey('hint'), padding: EdgeInsets.only(bottom: 12), child: _Hint()),
                            ),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _typeCode,
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), backgroundColor: Colors.white.withValues(alpha: .10)),
                              icon: const Icon(Icons.keyboard_alt_outlined),
                              label: const Text('Ketik kode member'),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => const Column(mainAxisSize: MainAxisSize.min, children: [
    Text('Arahkan kamera ke QR member', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
    SizedBox(height: 10),
    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      GlassPill('Kelas hari ini', icon: Icons.groups_rounded),
      GlassPill('Private training', icon: Icons.fitness_center_rounded),
    ]),
  ]);
}

/// Dimmed surround with a clear rounded frame, bold corner brackets, and a scan line that sweeps up and down.
class _ScanPainter extends CustomPainter {
  _ScanPainter({required this.animation, required this.color, required this.busy}) : super(repaint: animation);
  final Animation<double> animation;
  final Color color;
  final bool busy;

  static Rect frameRect(Size size) {
    final side = (size.width < size.height ? size.width : size.height) * .64;
    return Rect.fromCenter(center: Offset(size.width / 2, size.height * .38), width: side, height: side);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = frameRect(size);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(30));

    // Dark scrim with a hole for the frame.
    canvas.drawPath(Path()..addRect(Offset.zero & size)..addRRect(rr)..fillType = PathFillType.evenOdd, Paint()..color = Colors.black.withValues(alpha: .6));

    // Faint full frame.
    canvas.drawRRect(rr, Paint()..color = color.withValues(alpha: .35)..style = PaintingStyle.stroke..strokeWidth = 1.5);

    // Corner brackets.
    final bracket = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round;
    const len = 34.0;
    const r = 30.0;
    for (final c in [(rect.topLeft, 1.0, 1.0), (rect.topRight, -1.0, 1.0), (rect.bottomLeft, 1.0, -1.0), (rect.bottomRight, -1.0, -1.0)]) {
      final o = c.$1;
      final sx = c.$2;
      final sy = c.$3;
      final path = Path()
        ..moveTo(o.dx + sx * len, o.dy)
        ..lineTo(o.dx + sx * r, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + sy * r)
        ..lineTo(o.dx, o.dy + sy * len);
      canvas.drawPath(path, bracket);
    }

    // Sweeping scan line.
    final t = Curves.easeInOut.transform(animation.value);
    final y = rect.top + 18 + (rect.height - 36) * t;
    final line = Rect.fromLTRB(rect.left + 18, y - 1.5, rect.right - 18, y + 1.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(line, const Radius.circular(2)),
      Paint()..shader = LinearGradient(colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0)]).createShader(line),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(line.inflate(5), const Radius.circular(6)),
      Paint()..color = color.withValues(alpha: busy ? .22 : .12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
  }

  @override
  bool shouldRepaint(_ScanPainter old) => old.color != color || old.busy != busy;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.label, required this.onClose});
  final Map<String, dynamic> result;
  final String label;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final credit = asMap(result['credit']);
    final isClass = str(result['type']) == 'class';
    final time = isClass ? pick(result, ['schedule_time']) : Fmt.time(result['scheduled_start_time']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, borderRadius: BorderRadius.circular(20), border: Border.all(color: emerald, width: 2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(name: pick(result, ['member_name'], '?'), photo: result['member_photo'], size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.check_circle_rounded, color: emerald, size: 18), const SizedBox(width: 6), Text(label, style: const TextStyle(color: emerald, fontWeight: FontWeight.w900))]),
            const SizedBox(height: 4),
            Text(pick(result, ['member_name'], '-'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            Text([pick(result, ['title']), time].where((e) => e.isNotEmpty).join(' • '), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
            if (credit.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('1 kredit ${str(credit['package_name'])} terpakai • sisa ${toNum(credit['remaining']).toInt()}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
          ]),
        ),
        IconButton(visualDensity: VisualDensity.compact, onPressed: onClose, icon: const Icon(Icons.close_rounded)),
      ]),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onClose});
  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, borderRadius: BorderRadius.circular(20), border: Border.all(color: rose, width: 2)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.error_rounded, color: rose),
      const SizedBox(width: 12),
      Expanded(child: Text(message, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4))),
      IconButton(visualDensity: VisualDensity.compact, onPressed: onClose, icon: const Icon(Icons.close_rounded)),
    ]),
  );
}

/// Shown instead of the camera when it cannot start (permission refused, no camera, ...).
class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.error, required this.onRetry, required this.onType});
  final MobileScannerException error;
  final Future<void> Function() onRetry;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    final title = denied ? 'Izin kamera ditolak' : 'Kamera tidak dapat dibuka';
    final body = denied
        ? (kIsWeb
            ? 'Izinkan akses kamera untuk situs ini lewat ikon gembok di address bar browser, lalu tekan Coba lagi.'
            : 'Aktifkan izin kamera di Pengaturan > Aplikasi > Flexzone > Izin > Kamera, lalu kembali ke sini.')
        : 'Kamera tidak tersedia atau sedang dipakai aplikasi lain. Tekan Coba lagi, atau ketik kode member.';
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(denied ? Icons.no_photography_rounded : Icons.videocam_off_rounded, color: Colors.white70, size: 56),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.45)),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Coba lagi')),
          const SizedBox(height: 10),
          TextButton.icon(onPressed: onType, style: TextButton.styleFrom(foregroundColor: Colors.white), icon: const Icon(Icons.keyboard_alt_outlined), label: const Text('Ketik kode member')),
        ]),
      ),
    );
  }
}
