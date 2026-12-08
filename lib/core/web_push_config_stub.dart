import 'package:firebase_core/firebase_core.dart';

/// Firebase options and VAPID key for browser push. Only the web build can have them.
class WebPushConfig {
  const WebPushConfig(this.options, this.vapidKey);
  final FirebaseOptions options;
  final String vapidKey;
}

WebPushConfig? readWebPushConfig() => null;
