import 'dart:js_interop';

import 'package:firebase_core/firebase_core.dart';

/// Firebase options and VAPID key for browser push, read from web/firebase-config.js.
class WebPushConfig {
  const WebPushConfig(this.options, this.vapidKey);
  final FirebaseOptions options;
  final String vapidKey;
}

extension type _Cfg._(JSObject _) implements JSObject {
  external String? get apiKey;
  external String? get authDomain;
  external String? get projectId;
  external String? get storageBucket;
  external String? get messagingSenderId;
  external String? get appId;
  external String? get vapidKey;
}

@JS('FZ_FIREBASE')
external _Cfg? get _config;

/// Null until apiKey, appId and vapidKey are filled in, which keeps browser push off.
WebPushConfig? readWebPushConfig() {
  final c = _config;
  if (c == null) return null;
  final apiKey = c.apiKey ?? '', appId = c.appId ?? '', vapid = c.vapidKey ?? '';
  if (apiKey.isEmpty || appId.isEmpty || vapid.isEmpty) return null;
  return WebPushConfig(
    FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: c.messagingSenderId ?? '',
      projectId: c.projectId ?? '',
      authDomain: (c.authDomain ?? '').isEmpty ? null : c.authDomain,
      storageBucket: (c.storageBucket ?? '').isEmpty ? null : c.storageBucket,
    ),
    vapid,
  );
}
