import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/util.dart';

const brand = Color(0xFF1D4ED8);
const brandSoft = Color(0xFFEFF6FF);

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: brand, brightness: brightness);
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF0B1220) : const Color(0xFFF3F6FC);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: brand,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
      actionsIconTheme: IconThemeData(color: Colors.white),
      // Transparent bars so the app draws edge-to-edge. The top bar is always blue (light icons);
      // the bottom bar sits on the page background, so its icons follow the theme.
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF111A2E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: dark ? const Color(0xFF1E2A44) : Colors.transparent),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF111A2E) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    // Every bottom sheet: plain white (dark surface in dark mode), no Material 3 tint, rounded top.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF111A2E) : Colors.white,
      modalBackgroundColor: dark ? const Color(0xFF111A2E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
      side: BorderSide.none,
      backgroundColor: dark ? const Color(0xFF111A2E) : Colors.white,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      // Selected (active) filter chips use the same blue as the AppBar.
      selectedColor: brand,
      secondarySelectedColor: brand,
      secondaryLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white),
      checkmarkColor: Colors.white,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(14)),
      labelColor: Colors.white,
      unselectedLabelColor: scheme.onSurfaceVariant,
      labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      splashBorderRadius: BorderRadius.circular(14),
      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide.none,
        backgroundColor: dark ? const Color(0xFF111A2E) : Colors.white,
        selectedBackgroundColor: brand,
        selectedForegroundColor: Colors.white,
      ),
    ),
  );
}

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Colors.red.shade700 : null,
    ));
}

Future<bool> confirm(BuildContext context, String title, String body, {String action = 'Ya'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

/// Page scaffold with the shared padding and pull-to-refresh.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: dark ? null : [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: .07), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 24, 2, 10),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: -.2))),
      ?trailing,
    ]),
  );
}

/// Empty state: a soft gradient badge with the icon, a bold headline and a muted hint, plus an optional
/// action button. [message] may hold a second line after `\n`, shown as the hint.
class EmptyBox extends StatelessWidget {
  const EmptyBox(this.message, {super.key, this.icon = Icons.inbox_outlined, this.hint, this.actionLabel, this.onAction, this.actionIcon});
  final String message;
  final IconData icon;
  final String? hint;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = message.split('\n');
    final title = lines.first;
    final sub = hint ?? (lines.length > 1 ? lines.sublist(1).join(' ') : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(alignment: Alignment.center, children: [
              Container(width: 112, height: 112, decoration: BoxDecoration(shape: BoxShape.circle, color: brand.withValues(alpha: .06))),
              Container(width: 82, height: 82, decoration: BoxDecoration(shape: BoxShape.circle, color: brand.withValues(alpha: .10))),
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [brand, Color(0xFF06B6D4)]),
                  boxShadow: [BoxShadow(color: Color(0x401D4ED8), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: Icon(icon, size: 28, color: Colors.white),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          if (sub != null && sub.isNotEmpty) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.4, color: theme.hintColor)),
            ),
          ],
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: Colors.white), onPressed: onAction, icon: Icon(actionIcon ?? Icons.add_rounded, size: 20), label: Text(actionLabel!)),
          ],
        ]),
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox(this.message, {super.key, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.cloud_off_rounded, size: 44, color: Colors.red.shade400),
        const SizedBox(height: 10),
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Coba lagi')),
        ],
      ]),
    ),
  );
}

/// Loads data, shows a spinner / error / content, and keeps it fresh: pull-to-refresh, plus a silent
/// refresh every [interval] while the page is on screen and whenever the app returns to the foreground.
/// A silent refresh never shows a spinner or resets the scroll position, and only rebuilds when the data
/// actually changed, so the app behaves like it is live without a manual refresh.
class AsyncBody<T> extends StatefulWidget {
  const AsyncBody({super.key, required this.load, required this.builder, this.interval = const Duration(seconds: 15)});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final Duration interval;

  /// Master switch for the background refresh. The test suite turns it off (test/flutter_test_config.dart).
  static bool autoRefresh = true;

  @override
  State<AsyncBody<T>> createState() => _AsyncBodyState<T>();
}

class _AsyncBodyState<T> extends State<AsyncBody<T>> with WidgetsBindingObserver {
  T? _data;
  Object? _error;
  bool _hasData = false;
  bool _fetching = false;
  Timer? _timer;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch(silent: false);
    if (AsyncBody.autoRefresh) _timer = Timer.periodic(widget.interval, (_) => _fetch(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.resumed && AsyncBody.autoRefresh) _fetch(silent: true);
  }

  static bool _same(Object? a, Object? b) {
    try {
      return jsonEncode(a) == jsonEncode(b);
    } catch (_) {
      return false;
    }
  }

  Future<void> _fetch({required bool silent}) async {
    if (_fetching) return;
    if (silent) {
      // Only refresh a page that is showing: not behind another route/tab, and not while the app is in the background.
      if (!mounted || !_hasData || _lifecycle != AppLifecycleState.resumed || !TickerMode.valuesOf(context).enabled) return;
    }
    _fetching = true;
    try {
      final next = await widget.load();
      if (!mounted) return;
      if (!_hasData || !_same(next, _data)) {
        setState(() {
          _data = next;
          _hasData = true;
          _error = null;
        });
      }
    } catch (e) {
      // A failed silent refresh keeps what is on screen; only the first load (or a manual one) shows the error.
      if (mounted && (!silent || !_hasData)) {
        setState(() => _error = e);
        // a manual refresh that fails keeps the old content, but says so
        if (_hasData) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Gagal memperbarui: $e')));
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _reload() async {
    if (_fetching) return;
    setState(() => _error = null);
    await _fetch(silent: false);
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && !_hasData) {
      return ErrorBox('$_error', onRetry: () {
        setState(() => _error = null);
        _fetch(silent: false);
      });
    }
    if (!_hasData) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _reload,
      child: widget.builder(context, _data as T, _reload),
    );
  }
}

/// Scrollable list body that always supports pull-to-refresh.
Widget pageList(List<Widget> children, {EdgeInsets padding = const EdgeInsets.fromLTRB(16, 18, 16, 110)}) =>
    ListView(physics: const AlwaysScrollableScrollPhysics(), padding: padding, children: children);

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  static const _labels = {
    'active': 'Aktif', 'booked': 'Terdaftar', 'confirmed': 'Terkonfirmasi', 'scheduled': 'Terjadwal',
    'completed': 'Selesai', 'attended': 'Hadir', 'paid': 'Lunas', 'success': 'Berhasil',
    'pending': 'Menunggu', 'in_progress': 'Berlangsung', 'cancelled': 'Dibatalkan', 'canceled': 'Dibatalkan',
    'expired': 'Berakhir', 'failed': 'Gagal', 'no_show': 'Tidak hadir', 'suspended': 'Ditangguhkan',
    'approved': 'Disetujui', 'rejected': 'Ditolak', 'incomplete': 'Tidak selesai',
  };

  /// Indonesian label of a status code (the raw code when unknown).
  static String labelFor(String status) => _labels[status.toLowerCase()] ?? (status.isEmpty ? '-' : status);

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final color = switch (s) {
      'active' || 'completed' || 'attended' || 'paid' || 'success' || 'confirmed' || 'approved' => Colors.green.shade700,
      'pending' || 'scheduled' || 'booked' || 'in_progress' || 'suspended' || 'incomplete' => Colors.orange.shade800,
      'cancelled' || 'canceled' || 'failed' || 'rejected' || 'no_show' => Colors.red.shade700,
      _ => Colors.blueGrey.shade600,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
      child: Text(_labels[s] ?? (status.isEmpty ? '-' : status),
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photo, this.size = 44, this.onDark = false});
  final String name;
  final dynamic photo;
  final double size;

  /// Initial fallback for use on dark/blue backgrounds (hero cards): white letter on a translucent white disc.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final url = resolveImage(photo);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: onDark ? Colors.white.withValues(alpha: .24) : brand.withValues(alpha: .14),
      foregroundImage: url == null ? null : NetworkImage(url),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: Text(initial, style: TextStyle(color: onDark ? Colors.white : brand, fontWeight: FontWeight.w800, fontSize: size * .4)),
    );
  }
}

/// Photos on fzonegym.com/storage are fetched from the same server as the API. With a relative
/// API_BASE they go through this app's origin instead.
String? resolveImage(dynamic value) {
  final raw = str(value);
  if (raw.isEmpty || raw.contains('ui-avatars.com')) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null) return null;
  final own = uri.path.startsWith('/storage/') && (!uri.hasScheme || uri.host.endsWith('fzonegym.com'));
  if (own) {
    // Web only: copies cached without the CORS header (browser or CDN) would block the picture, so the web app asks under
    // its own address. A URL that already has a query is left untouched.
    final path = uri.hasQuery ? '${uri.path}?${uri.query}' : (kIsWeb ? '${uri.path}?web=1' : uri.path);
    return AppConfig.apiBase.startsWith('/') ? Uri.base.resolve(path).toString() : '${Uri.parse(AppConfig.apiBase).origin}$path';
  }
  return uri.hasScheme ? raw : null;
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: brand, size: 22),
      const SizedBox(height: 10),
      Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
      Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
    ]),
  );
}

Future<T?> runAction<T>(BuildContext context, Future<T> Function() action, {String? success}) async {
  try {
    final r = await action();
    if (success != null && context.mounted) toast(context, success);
    return r;
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
  }
  return null;
}
