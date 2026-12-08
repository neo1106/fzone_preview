// Duitku POP checkout overlay. On the web it loads Duitku's script and opens the payment
// overlay inside the page; on other platforms it does nothing (they use an in-app WebView).
export 'duitku_pop_stub.dart' if (dart.library.js_interop) 'duitku_pop_web.dart';
