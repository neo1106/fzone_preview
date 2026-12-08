import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/home_page.dart';
import 'package:fzone_preview/trainer/sessions_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

/// A session as `GET /trainer/sessions` sends it: client and package are objects.
Map<String, dynamic> _apiSession(int id, String client, {String status = 'scheduled', String package = 'PT 12 Sesi'}) => {
  'id': id,
  'scheduled_date': '2026-11-02',
  'start_time': '2026-11-02T09:00:00+07:00',
  'end_time': '2026-11-02T10:00:00+07:00',
  'status': status,
  'session_type': 'Personal Training',
  'location': 'Studio PT',
  'member': {'id': 10 + id, 'name': client, 'avatar': null, 'phone': '0812', 'email': 'x@y.z'},
  'package': {'id': 1, 'name': package, 'duration_minutes': 60},
  'training_mode': 'session',
  'workout_day': null,
  'can_start': false,
  'can_complete': true,
  'can_cancel': false,
  'can_reschedule': true,
};

Widget _tile(Map<String, dynamic> s) => MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: SessionTile(s))));

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('shows the client of a session from the sessions API (nested member and package)', (tester) async {
    await tester.pumpWidget(_tile(_apiSession(1, 'Budi Santoso')));
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('PT 12 Sesi'), findsOneWidget); // package name, not the raw object
    expect(find.textContaining('{id'), findsNothing);
    expect(find.text('-'), findsNothing);
  });

  testWidgets('still shows the flat shape of the dashboard and schedule', (tester) async {
    await tester.pumpWidget(_tile({'id': 2, 'client_name': 'Citra Dewi', 'package': 'PT Workout', 'start_time': '09:00', 'end_time': '10:00', 'status': 'scheduled'}));
    expect(find.text('Citra Dewi'), findsOneWidget);
    expect(find.textContaining('PT Workout'), findsOneWidget);
  });

  testWidgets('a session without any client info falls back to a dash', (tester) async {
    await tester.pumpWidget(_tile({'id': 3, 'status': 'scheduled'}));
    expect(find.text('-'), findsWidgets); // the name, and the avatar initial
  });

  test('client and package helpers', () {
    expect(sessionClientName(_apiSession(1, 'Dedi')), 'Dedi');
    expect(sessionClientName({'client_name': 'Eka', 'member': {'name': 'Ignored'}}), 'Eka'); // flat wins
    expect(sessionClientName({'member_name': 'Fani'}), 'Fani');
    expect(sessionClientName({'client': {'name': 'x'}, 'member': {'name': 'Gita'}}), 'Gita');
    expect(sessionClientName({'client': {'name': 'x'}}), '-'); // an object is never printed
    expect(sessionPackageName(_apiSession(1, 'x', package: 'PT Gold')), 'PT Gold');
    expect(sessionPackageName({'package': 'Flat', 'session_type': 'Other'}), 'Flat');
    expect(sessionPackageName({'session_type': 'Personal Training'}), 'Personal Training');
  });

  testWidgets('the Sessions page lists the clients, and confirmations name them', (tester) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/trainer/sessions')) {
        return http.Response(jsonEncode({'success': true, 'data': [_apiSession(1, 'Budi Santoso'), _apiSession(2, 'Citra Dewi', status: 'completed')]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Citra Dewi'), findsOneWidget);
      expect(find.text('-'), findsNothing);
    }, () => client);
  });

  testWidgets('cancelling a session asks for a reason and sends it (the API requires one)', (tester) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? sent;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/trainer/sessions/1/cancel')) {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{"success":true,"message":"ok"}', 200, headers: _json);
      }
      if (req.url.path.endsWith('/trainer/sessions')) {
        return http.Response(jsonEncode({'success': true, 'data': [_apiSession(1, 'Budi Santoso')]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byType(PopupMenuItem<String>).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Batalkan sesi Budi Santoso?'), findsOneWidget);
      // the confirm button stays disabled until a reason is typed
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Batalkan sesi')).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Klien sakit');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Batalkan sesi'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(sent, {'reason': 'Klien sakit'});
    }, () => client);
  });

  testWidgets('a session already in progress can still be cancelled; finished ones cannot', (tester) async {
    tester.view.physicalSize = const Size(900, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/trainer/sessions')) {
        return http.Response(jsonEncode({'success': true, 'data': [_apiSession(1, 'Budi Santoso', status: 'in_progress'), _apiSession(2, 'Citra Dewi', status: 'completed')]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final menus = find.byType(PopupMenuButton<String>);
      await tester.tap(menus.at(0)); // the running one
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Batalkan'), findsOneWidget);
      expect(find.text('Selesaikan'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5)); // close the menu
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(menus.at(1)); // the completed one
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Batalkan'), findsNothing);
    }, () => client);
  });
}
