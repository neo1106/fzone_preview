import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'push.dart';

/// App-wide configuration. Web and native builds call the API of demo.fzonegym.com;
/// override with --dart-define=API_BASE=... (web calls are cross-origin, so the API must allow CORS).
class AppConfig {
  static const String apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://demo.fzonegym.com/api/mobile/v1');
  static const String appName = 'FlexZone Gym';

  /// Centralised Laravel Reverb (WebSocket) host. The app key is public: it only identifies the app;
  /// private channels are authorised by the API with the session token.
  static const String reverbHost = String.fromEnvironment('REVERB_HOST', defaultValue: 'reverb.houseofpals.com');
  static const String reverbKey = String.fromEnvironment('REVERB_KEY', defaultValue: 'xaljaznrp3nf5ybszauv');
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.body});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? body;

  @override
  String toString() => message;
}

/// Thin JSON client for the Flexzone mobile API.
class ApiClient {
  ApiClient({this.token, this.onUnauthorized});

  String? token;
  void Function()? onUnauthorized;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final base = AppConfig.apiBase.endsWith('/')
        ? AppConfig.apiBase.substring(0, AppConfig.apiBase.length - 1)
        : AppConfig.apiBase;
    final full = Uri.base.resolve('$base$path');
    if (query == null || query.isEmpty) return full;
    return full.replace(
      queryParameters: {
        ...full.queryParameters,
        ...query.map((k, v) => MapEntry(k, '$v')),
      },
    );
  }

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => http.get(_uri(path, query), headers: _headers));

  /// [logoutOnUnauthorized] is false for background calls (e.g. realtime auth) whose 401 must not end the session.
  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body, bool logoutOnUnauthorized = true}) =>
      _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})), logoutOnUnauthorized: logoutOnUnauthorized);

  /// Multipart POST for forms with a photo (proof of expense, doctor's note).
  Future<Map<String, dynamic>> upload(String path, {required Map<String, String> fields, String? fileField, List<int>? bytes, String? filename}) =>
      _send(timeout: const Duration(seconds: 90), () async {
        final request = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll({'Accept': 'application/json', if (token != null) 'Authorization': 'Bearer $token'})
          ..fields.addAll(fields);
        if (fileField != null && bytes != null) request.files.add(http.MultipartFile.fromBytes(fileField, bytes, filename: filename ?? 'foto.jpg'));
        return http.Response.fromStream(await request.send());
      });

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) =>
      _send(() => http.put(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<Map<String, dynamic>> delete(String path, {Map<String, dynamic>? body}) =>
      _send(() => http.delete(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request, {bool logoutOnUnauthorized = true, Duration timeout = const Duration(seconds: 30)}) async {
    http.Response res;
    try {
      res = await request().timeout(timeout);
    } catch (_) {
      throw ApiException('Tidak dapat terhubung ke server. Periksa koneksi internet Anda.');
    }

    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {}

    if (res.statusCode >= 200 && res.statusCode < 300 && json != null && json['success'] != false) {
      return json;
    }
    if (res.statusCode == 401 && logoutOnUnauthorized) onUnauthorized?.call();
    throw ApiException(
      _messageFrom(json) ?? 'Terjadi kesalahan (${res.statusCode}).',
      statusCode: res.statusCode,
      body: json,
    );
  }

  String? _messageFrom(Map<String, dynamic>? json) {
    if (json == null) return null;
    final errors = json['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return '${first.first}';
    }
    final message = json['message'];
    return message is String && message.isNotEmpty ? message : null;
  }
}

enum UserRole { member, trainer, staff }

/// Logged-in user and token, persisted across reloads.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  static const _tokenKey = 'fzp_token';
  static const _userKey = 'fzp_user';

  late final ApiClient api = ApiClient(onUnauthorized: () => logout(remote: false));

  String? _token;
  Map<String, dynamic>? _user;
  bool loaded = false;

  bool get isLoggedIn => _token != null && _user != null;
  Map<String, dynamic> get user => _user ?? const {};
  String get name => '${user['name'] ?? ''}';
  String get firstName => name.split(' ').first;

  /// Staff QR check-in is offered unless the server says attendance comes from the fingerprint machine.
  bool get qrCheckin => user['qr_checkin'] != false;

  UserRole get role {
    final roles = [
      '${user['user_type'] ?? ''}',
      ...((user['roles'] as List?) ?? const []).map((r) => '$r'),
    ];
    if (roles.contains('member')) return UserRole.member;
    if (roles.contains('trainer')) return UserRole.trainer;
    // Every other account (cashier, marketing, manager, finance, owner, ...) uses the staff app.
    return UserRole.staff;
  }

  String get prefix => switch (role) {
    UserRole.member => '/member',
    UserRole.trainer => '/trainer',
    UserRole.staff => '/staff',
  };

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString(_tokenKey);
      final raw = prefs.getString(_userKey);
      _user = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      _token = null;
      _user = null;
    }
    api.token = _token;
    loaded = true;
    notifyListeners();
    if (isLoggedIn) unawaited(PushService.instance.register());
  }

  /// Universal login: the server detects whether the account is a member or trainer.
  Future<void> login(String identifier, String password) async {
    final res = await api.post('/auth/login', body: {'identifier': identifier.trim(), 'password': password});
    final token = res['access_token'] as String?;
    final user = res['user'] as Map<String, dynamic>?;
    if (token == null || user == null) throw ApiException('Respons login tidak valid.');

    _token = token;
    _user = user;
    api.token = token;

    await _persist();
    notifyListeners();
    unawaited(PushService.instance.register());
  }

  Future<void> updateUser(Map<String, dynamic> fields) async {
    if (_user == null) return;
    _user = {..._user!, for (final e in fields.entries) if (e.value != null) e.key: e.value};
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, _token ?? '');
      await prefs.setString(_userKey, jsonEncode(_user));
    } catch (_) {}
  }

  Future<void> logout({bool remote = true}) async {
    final token = _token;
    final isMember = role == UserRole.member;
    if (remote && token != null) unawaited(PushService.instance.unregister(ApiClient(token: token), prefix));
    _token = null;
    _user = null;
    api.token = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
    } catch (_) {}
    notifyListeners();

    if (remote && token != null) {
      unawaited(ApiClient(token: token)
          .post(isMember ? '/auth/member/logout' : '/auth/logout')
          .then((_) {}, onError: (_) {}));
    }
  }
}
