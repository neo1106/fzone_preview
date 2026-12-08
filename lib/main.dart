import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'auth/auth_gate.dart';
import 'core/api.dart';
import 'core/connection_check.dart';
import 'core/notifications_hub.dart';
import 'member/member_shell.dart';
import 'staff/staff_shell.dart';
import 'trainer/trainer_shell.dart';
import 'ui/kit.dart';
import 'ui/splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars (Android edge-to-edge); the bar colours/icons follow the theme (see buildTheme).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const BootApp());
}

/// Shows the splash while the locale data and the saved session load (and for a short minimum),
/// checking meanwhile that the device is online and the API answers. If either fails the splash
/// explains which and offers a retry; otherwise it hands over to the app.
class BootApp extends StatefulWidget {
  const BootApp({super.key, this.check = checkConnection});

  /// The connectivity check (replaceable in tests).
  final Future<ConnectionResult> Function({void Function(String stage)? onStage}) check;

  @override
  State<BootApp> createState() => _BootAppState();
}

class _BootAppState extends State<BootApp> {
  bool _ready = false;
  String _message = 'Memeriksa koneksi internet…';
  ConnectionResult? _failure;
  late final Future<void> _init = () async {
    await initializeDateFormatting('id_ID');
    await Session.instance.load();
  }();

  @override
  void initState() {
    super.initState();
    _start(minimum: const Duration(milliseconds: 5000));
  }

  Future<void> _start({required Duration minimum}) async {
    setState(() {
      _failure = null;
      _message = 'Memeriksa koneksi internet…';
    });
    final results = await Future.wait<Object?>([
      widget.check(onStage: (stage) {
        if (mounted) setState(() => _message = stage == 'server' ? 'Menghubungkan ke server…' : 'Memeriksa koneksi internet…');
      }),
      _init,
      Future<void>.delayed(minimum),
    ]);
    if (!mounted) return;
    final result = results[0] as ConnectionResult;
    setState(() {
      if (result == ConnectionResult.ok) {
        _ready = true;
      } else {
        _failure = result;
      }
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 350),
    child: _ready
        ? const FlexzoneApp(key: ValueKey('app'))
        : MaterialApp(
            key: const ValueKey('splash'),
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            home: SplashScreen(
              message: _message,
              errorTitle: switch (_failure) {
                ConnectionResult.noInternet => 'Tidak ada koneksi internet',
                ConnectionResult.serverDown => 'Tidak dapat terhubung ke server',
                _ => null,
              },
              errorDetail: switch (_failure) {
                ConnectionResult.noInternet => 'Periksa Wi-Fi atau data seluler Anda, lalu coba lagi.',
                ConnectionResult.serverDown => 'Server sedang tidak dapat dijangkau. Coba lagi beberapa saat lagi.',
                _ => null,
              },
              onRetry: () => _start(minimum: const Duration(milliseconds: 800)),
            ),
          ),
  );
}

class FlexzoneApp extends StatelessWidget {
  const FlexzoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: appMessengerKey,
          navigatorKey: appNavigatorKey,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          // Always show/pick time in 24-hour format (time pickers and TimeOfDay.format), whatever the phone's setting.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: !s.isLoggedIn
              ? const AuthGate()
              : s.role == UserRole.trainer
                  ? const TrainerShell()
                  : s.role == UserRole.staff
                      ? const StaffShell()
                      : const MemberShell(),
        );
      },
    );
  }
}
