// The backend (kreait, FCM v1 `token`) sends to classic registration tokens, so getToken/onTokenRefresh are used on purpose:
// the replacement API (register/onRegistered) yields a Firebase Installation ID instead.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'notifications_hub.dart';
import 'web_push_config.dart';

/// Push (FCM) for Android, iOS and the web preview. The browser needs the Firebase Web App config in
/// web/firebase-config.js; without it web push stays off.
/// Every failure is swallowed: push must never block login or the app.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  bool _ready = false;
  String? _registered;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;

  WebPushConfig? get _web => kIsWeb ? readWebPushConfig() : null;

  bool get _supported => kIsWeb ? _web != null : (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  String get _deviceType => kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');
  String get _deviceName => kIsWeb ? 'Web browser' : (defaultTargetPlatform == TargetPlatform.iOS ? 'iPhone' : 'Android');

  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      await Firebase.initializeApp(options: _web?.options);
      _ready = true;
    } catch (e) {
      debugPrint('Push: Firebase not available ($e)');
    }
  }

  /// Asks for permission (Android 13+/iOS), then sends this device's token to the backend for the logged-in account.
  Future<void> register() async {
    if (!_supported) return;
    await init();
    if (!_ready || !Session.instance.isLoggedIn) return;
    try {
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await fm.getToken(vapidKey: _web?.vapidKey);
      if (token == null) return;
      await _send(token);
      _refresh ??= fm.onTokenRefresh.listen((t) => unawaited(_send(t)));
      // FCM shows nothing while the app is open: iOS gets a system banner, the others an in-app one.
      await fm.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      _foreground ??= FirebaseMessaging.onMessage.listen(_showForeground);
    } catch (e) {
      debugPrint('Push: register failed ($e)');
    }
  }

  void _showForeground(RemoteMessage m) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) return; // the system banner already covers it
    final n = m.notification;
    final title = n?.title ?? '', body = n?.body ?? '';
    if (title.isEmpty && body.isEmpty) return;
    appMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title.isNotEmpty) Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          if (body.isNotEmpty) Text(body),
        ]),
      ));
  }

  Future<void> _send(String token) async {
    final s = Session.instance;
    if (!s.isLoggedIn) return;
    await s.api.post('${s.prefix}/device-token', body: {
      'device_token': token,
      'device_type': _deviceType,
      'device_name': _deviceName,
    }, logoutOnUnauthorized: false);
    _registered = token;
  }

  /// Removes this device from the account that is logging out (call before the session token is cleared).
  Future<void> unregister(ApiClient api, String prefix) async {
    final token = _registered;
    if (!_ready || token == null) return;
    _registered = null;
    try {
      await api.delete('$prefix/device-token', body: {'device_token': token});
    } catch (_) {}
  }
}
