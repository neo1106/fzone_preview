import 'dart:async';

import 'package:http/http.dart' as http;

import 'api.dart';
import 'device_online.dart';

enum ConnectionResult { ok, noInternet, serverDown }

/// Checks, in order, that the device is online and that the API server answers.
/// Any HTTP answer from the API (even 401/404) proves it is reachable; only a failed request or a
/// gateway error (502-504, Cloudflare 52x) counts as the server being down.
/// [onStage] is told which step is running: `internet` then `server`.
Future<ConnectionResult> checkConnection({void Function(String stage)? onStage}) async {
  // The server answering is the proof that the phone is online, so ask it first. Only when that fails is the device
  // probed to tell "no internet" from "server down" (a pre-flight lookup of some public site gave false "offline" on iOS).
  onStage?.call('internet');
  onStage?.call('server');
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final res = await http.get(Uri.base.resolve(AppConfig.apiBase), headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 10));
      final c = res.statusCode;
      if (c == 502 || c == 503 || c == 504 || (c >= 520 && c <= 530)) return ConnectionResult.serverDown;
      return ConnectionResult.ok;
    } catch (_) {
      // first attempts right after launch can fail while iOS is still bringing the network up: try once more
      if (attempt == 0) await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
  }
  return await deviceOnline() ? ConnectionResult.serverDown : ConnectionResult.noInternet;
}
