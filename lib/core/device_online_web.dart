import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<bool> deviceOnline() async {
  try {
    final nav = globalContext['navigator'] as JSObject?;
    return nav?['onLine'].dartify() != false;
  } catch (_) {
    return true; // unknown: let the server check decide
  }
}
