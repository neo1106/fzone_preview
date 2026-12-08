import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'realtime.dart';
import 'util.dart';

/// Keys so a notification banner can be shown, and the notifications page opened, from outside a widget.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();
final appNavigatorKey = GlobalKey<NavigatorState>();

/// A chat event received over Reverb (`chat.message` or `chat.read`).
class ChatEvent {
  const ChatEvent(this.name, this.data);
  final String name;
  final Map<String, dynamic> data;
}

/// Unread notification count for the signed-in user, kept fresh three ways:
/// instantly over Reverb, every [_pollEvery] as a safety net, and whenever the app comes back to the foreground.
class NotificationsHub with WidgetsBindingObserver {
  NotificationsHub._();
  static final NotificationsHub instance = NotificationsHub._();

  static const _pollEvery = Duration(seconds: 45);

  /// Number of unread notifications (shown on the bell).
  final unread = ValueNotifier<int>(0);

  /// Bumped for every notification that arrives live, so open screens can reload.
  final arrivals = ValueNotifier<int>(0);

  /// Called with (title, message) for a notification that arrived live.
  void Function(String title, String message)? onIncoming;

  /// Staff chat: unread messages, live events, whether this account may chat, and the conversation on screen.
  final chatUnread = ValueNotifier<int>(0);
  final chatEvents = ValueNotifier<ChatEvent?>(null);
  final chatAvailable = ValueNotifier<bool>(false);
  int? openChat;

  /// Called for a message from someone else in a conversation that is not on screen.
  void Function(Map<String, dynamic> message)? onChat;

  RealtimeChannel? _channel;
  Timer? _poll;
  bool _started = false;

  String get _prefix => Session.instance.prefix; // /member or /trainer

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    refresh();
    _poll = Timer.periodic(_pollEvery, (_) => refresh());

    final s = Session.instance;
    final id = s.user['id'];
    if (id == null) return;
    // Members listen on member.{id}; trainers and staff on their user channel.
    final isMember = s.role == UserRole.member;
    _channel = RealtimeChannel(
      isMember ? 'member.$id' : 'App.Models.User.$id',
      authPath: isMember ? '/member/broadcasting/auth' : '/broadcasting/auth',
      onEvent: (event, data) {
        if (event.startsWith('chat.')) {
          _onChat(event, data);
          return;
        }
        if (event != 'notification.created') return;
        refresh();
        arrivals.value++;
        onIncoming?.call(pick(data, ['title'], 'Notifikasi baru'), pick(data, ['message']));
      },
    )..connect();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _channel?.close();
    _channel = null;
    unread.value = 0;
    chatUnread.value = 0;
    chatAvailable.value = false;
    openChat = null;
  }

  void _onChat(String event, Map<String, dynamic> data) {
    chatEvents.value = ChatEvent(event, data);
    final mine = '${data['user_id']}' == '${Session.instance.user['id']}';
    if (event != 'chat.message' || mine) return;
    if (toNum(data['conversation_id']).toInt() != openChat) {
      refreshChat();
      onChat?.call(data);
    }
  }

  Future<void> refreshChat() async {
    // Members have no staff chat.
    if (Session.instance.role == UserRole.member) return;
    try {
      final res = await Session.instance.api.get('/staff/chat/unread');
      chatUnread.value = toNum(asMap(res['data'])['unread']).toInt();
      chatAvailable.value = true;
    } catch (_) {
      // Not eligible, or offline: keep what we have.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  /// Whether staff check in with a QR code. False when attendance comes from the fingerprint machine.
  Future<void> refreshAttendanceMode() async {
    final s = Session.instance;
    if (s.role == UserRole.member) return;
    try {
      final res = await s.api.get('${s.prefix}/attendance/recent', query: {'limit': 1});
      final qr = asMap(res['data'])['qr_checkin'] != false;
      if (s.user['qr_checkin'] != qr) await s.updateUser({'qr_checkin': qr});
    } catch (_) {
      // Keep what we know.
    }
  }

  Future<void> refresh() async {
    refreshAttendanceMode();
    refreshChat();
    try {
      final res = await Session.instance.api.get('$_prefix/notifications', query: {'per_page': 1});
      final n = toNum(res['unread_count'] ?? asMap(res['data'])['unread_count']).toInt();
      if (n != unread.value) unread.value = n;
    } catch (_) {
      // Keep the last known count; the next refresh will try again.
    }
  }
}
