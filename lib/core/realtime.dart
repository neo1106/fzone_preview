import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'api.dart';

/// Minimal Laravel Reverb (Pusher protocol) client: one private channel, authorised through the API
/// with the session token, answering pings and reconnecting by itself.
class RealtimeChannel {
  RealtimeChannel(this.channel, {required this.onEvent, required this.authPath});

  /// Channel name without the `private-` prefix, e.g. `member.12`.
  final String channel;

  /// API endpoint that signs the subscription (members and staff have different ones).
  final String authPath;

  /// Called with the event name and its decoded payload.
  final void Function(String event, Map<String, dynamic> data) onEvent;

  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  Timer? _retryTimer;
  Duration _activityTimeout = const Duration(seconds: 30);
  int _attempt = 0;
  bool _closed = false;

  String get _privateName => 'private-$channel';

  void connect() {
    if (_closed) return;
    final uri = Uri(
      scheme: 'wss',
      host: AppConfig.reverbHost,
      path: '/app/${AppConfig.reverbKey}',
      queryParameters: {'protocol': '7', 'client': 'flexzone-dart', 'version': '1.0'},
    );
    try {
      _socket = WebSocketChannel.connect(uri);
      _sub = _socket!.stream.listen(_onMessage, onError: (_) => _scheduleReconnect(), onDone: _scheduleReconnect);
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void close() {
    _closed = true;
    _retryTimer?.cancel();
    _teardown();
  }

  void _teardown() {
    _pingTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    _socket?.sink.close();
    _socket = null;
  }

  void _send(String event, Map<String, dynamic> data) => _socket?.sink.add(jsonEncode({'event': event, 'data': data}));

  Future<void> _onMessage(dynamic raw) async {
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode('$raw') as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    _resetPing();

    final event = '${msg['event']}';
    var data = msg['data'];
    if (data is String) {
      try {
        data = jsonDecode(data); // Pusher sends `data` as a JSON string
      } catch (_) {}
    }
    final payload = data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};

    switch (event) {
      case 'pusher:connection_established':
        _attempt = 0;
        final timeout = (payload['activity_timeout'] as num?)?.toInt();
        if (timeout != null && timeout > 0) _activityTimeout = Duration(seconds: timeout);
        await _subscribe('${payload['socket_id']}');
      case 'pusher:ping':
        _send('pusher:pong', {});
      case 'pusher:error':
      case 'pusher_internal:subscription_succeeded':
      case 'pusher:pong':
        break;
      default:
        if (msg['channel'] == _privateName) onEvent(event, payload);
    }
  }

  Future<void> _subscribe(String socketId) async {
    try {
      final res = await Session.instance.api.post(authPath, body: {'socket_id': socketId, 'channel_name': _privateName}, logoutOnUnauthorized: false);
      _send('pusher:subscribe', {'auth': res['auth'], 'channel': _privateName});
    } catch (_) {
      // No access (or the token expired): the periodic refresh keeps the app up to date, so stop here.
      close();
    }
  }

  /// Pings when the connection has been quiet, as Pusher clients must, so it is not dropped as inactive.
  void _resetPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer(_activityTimeout, () => _send('pusher:ping', {}));
  }

  void _scheduleReconnect() {
    _teardown();
    if (_closed) return;
    _attempt++;
    final seconds = (1 << _attempt.clamp(0, 6)).clamp(2, 60);
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), connect);
  }
}
