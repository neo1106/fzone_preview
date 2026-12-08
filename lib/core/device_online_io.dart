import 'dart:async';
import 'dart:io';

import 'api.dart';

/// Whether the phone can reach the internet at all. A single DNS lookup of one public site is not reliable, especially
/// on iOS: it fails right after launch or after the "allow wireless data" prompt, and on networks or VPNs that block
/// that one site. So several independent probes run together (the app's own API host, other well-known hosts, and plain
/// TCP connects that need no DNS), any success counts, and the whole round is retried once before giving up.
Future<bool> deviceOnline() async {
  for (var round = 0; round < 2; round++) {
    if (await _probeRound()) return true;
    if (round == 0) await Future<void>.delayed(const Duration(seconds: 1));
  }
  return false;
}

Future<bool> _probeRound() {
  final done = Completer<bool>();
  var pending = 0;
  void report(bool ok) {
    if (done.isCompleted) return;
    if (ok) {
      done.complete(true);
    } else if (--pending == 0) {
      done.complete(false);
    }
  }

  Future<void> probe(Future<bool> Function() run) {
    pending++;
    return run().then(report, onError: (_) => report(false));
  }

  final apiHost = Uri.tryParse(AppConfig.apiBase)?.host ?? '';
  final lookups = <String>[if (apiHost.isNotEmpty) apiHost, 'www.apple.com', 'one.one.one.one', 'google.com'];
  for (final host in lookups) {
    probe(() async {
      final r = await InternetAddress.lookup(host).timeout(const Duration(seconds: 5));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    });
  }
  // plain TCP connects to public resolvers: no DNS involved
  for (final ip in const ['1.1.1.1', '8.8.8.8']) {
    probe(() async {
      final s = await Socket.connect(ip, 443, timeout: const Duration(seconds: 5));
      s.destroy();
      return true;
    });
  }
  return done.future.timeout(const Duration(seconds: 8), onTimeout: () => false);
}
