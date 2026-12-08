import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Opens the Duitku POP overlay for [reference]. [onEvent] receives
/// `success`, `pending`, `error` or `close` as the customer moves through the overlay.
/// Returns false when the script could not be loaded.
Future<bool> openDuitkuPop({required String reference, required String scriptUrl, void Function(String event)? onEvent}) async {
  try {
    if (!globalContext.has('checkout')) {
      await _loadScript(scriptUrl);
    }
    if (!globalContext.has('checkout')) return false;

    final checkout = globalContext['checkout'] as JSObject;
    final options = JSObject();
    for (final name in const ['success', 'pending', 'error', 'close']) {
      options['${name}Event'] = ((JSAny? _) {
        onEvent?.call(name);
      }).toJS;
    }
    options['defaultLanguage'] = 'id'.toJS;
    checkout.callMethod('process'.toJS, reference.toJS, options);
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _loadScript(String url) {
  final done = Completer<void>();
  final document = globalContext['document'] as JSObject;
  final script = document.callMethod('createElement'.toJS, 'script'.toJS) as JSObject;
  script['src'] = url.toJS;
  script['onload'] = ((JSAny? _) {
    if (!done.isCompleted) done.complete();
  }).toJS;
  script['onerror'] = ((JSAny? _) {
    if (!done.isCompleted) done.completeError('Gagal memuat skrip pembayaran');
  }).toJS;
  (document['head'] as JSObject).callMethod('appendChild'.toJS, script);
  return done.future.timeout(const Duration(seconds: 15));
}
