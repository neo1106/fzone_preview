import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/session_workout_panel.dart';
import 'package:fzone_preview/trainer/sessions_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

Map<String, dynamic> _session(int id, String client, {String mode = 'workout', String status = 'scheduled'}) => {
  'id': id,
  'status': status,
  'scheduled_date': '2026-11-02',
  'start_time': '2026-11-02T09:00:00+07:00',
  'end_time': '2026-11-02T10:00:00+07:00',
  'member': {'id': 10 + id, 'name': client, 'avatar': null},
  'package': {'id': 1, 'name': 'PT Workout 12'},
  'training_mode': mode,
  'workout_day': {'id': 4, 'name': 'Push Day'},
  'can_reschedule': true,
};

Map<String, dynamic> _panel({String status = 'scheduled', String? reason, List<Map<String, dynamic>>? exercises}) => {
  'id': 1,
  'status': status,
  'client_name': 'Budi Santoso',
  'workout_day': {'id': 4, 'name': 'Push Day'},
  'scheduled_date': '2026-11-02',
  'start_time': '09:00',
  'notes': null,
  'incomplete_reason': reason,
  'exercises': exercises ??
      [
        {'exercise_id': 11, 'name': 'Bench Press', 'sets': 4, 'reps': '8-12', 'weight': '40', 'rest_seconds': 60, 'done': false},
        {'exercise_id': 12, 'name': 'Shoulder Press', 'sets': 3, 'reps': '10', 'weight': null, 'rest_seconds': 45, 'done': false},
        {'exercise_id': 13, 'name': 'Triceps Dip', 'sets': 3, 'reps': 'AMRAP', 'weight': null, 'rest_seconds': null, 'done': false},
      ],
};

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  test('completion body: only ticked exercises, numbers the log can store, optional note', () {
    final ex = [for (final e in asListOf(_panel()['exercises'])) e];
    final body = completionBody(ex, {11, 13}, '  fokus dada  ');
    expect(body['session_notes'], 'fokus dada');
    final list = body['exercises'] as List;
    expect(list.length, 2);
    expect(list[0], {'gym_exercise_id': 11, 'sets': 4, 'reps': 8, 'weight': 40.0}); // "8-12" -> 8
    expect(list[1], {'gym_exercise_id': 13, 'sets': 3}); // "AMRAP" has no number, no weight
    expect(completionBody(ex, {}, ''), isEmpty); // nothing ticked, no note: nothing extra is sent
    // timed exercises keep how long they took
    final timed = completionBody(ex, {11, 12}, '', seconds: {11: 95});
    expect((timed['exercises'] as List)[0]['duration_seconds'], 95);
    expect((timed['exercises'] as List)[1].containsKey('duration_seconds'), isFalse);
    expect(planInt('8-12'), 8);
    expect(planInt(null), isNull);
  });

  Future<void> openSheet(WidgetTester tester, MockClient client, {String clientName = 'Budi Santoso'}) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text(clientName));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  MockClient api({required Map<String, dynamic> panel, List<Map<String, dynamic>>? sessions, void Function(String path, Map<String, dynamic> body)? onPost}) => MockClient((req) async {
    final p = req.url.path;
    if (req.method == 'POST') {
      onPost?.call(p, req.body.isEmpty ? {} : jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response('{"success":true,"message":"ok"}', 200, headers: _json);
    }
    if (p.endsWith('/workout')) return http.Response(jsonEncode({'success': true, 'data': panel}), 200, headers: _json);
    if (p.endsWith('/trainer/sessions')) return http.Response(jsonEncode({'success': true, 'data': sessions ?? [_session(1, 'Budi Santoso')]}), 200, headers: _json);
    return http.Response('{"success":true,"data":[]}', 200, headers: _json);
  });

  testWidgets('tapping a workout session opens the panel; ticking and "Selesai" sends the done exercises', (tester) async {
    String? postedPath;
    Map<String, dynamic>? posted;
    final client = api(panel: _panel(), onPost: (p, b) {
      postedPath = p;
      posted = b;
    });
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Latihan hari ini'), findsOneWidget);
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('4 × 8-12 • 40 kg • istirahat 60 dtk'), findsOneWidget);
      expect(find.text('0/3'), findsOneWidget);
      expect(find.text('Tidak selesai'), findsWidgets);

      await tester.tap(find.text('Bench Press'));
      await tester.pump();
      expect(find.text('1/3'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Beban naik 2.5 kg');

      await tester.tap(find.text('Selesai').last);
      await tester.pump(const Duration(milliseconds: 400));
      // 2 of 3 exercises are not ticked: the trainer is asked first
      expect(find.textContaining('2 dari 3 latihan belum dicentang'), findsOneWidget);
      await tester.tap(find.text('Ya, selesai'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(postedPath, endsWith('/trainer/sessions/1/complete'));
      expect(posted!['session_notes'], 'Beban naik 2.5 kg');
      expect((posted!['exercises'] as List).single, {'gym_exercise_id': 11, 'sets': 4, 'reps': 8, 'weight': 40.0});
    }, () => client);
  });

  testWidgets('"Tidak selesai" needs a reason before it is sent', (tester) async {
    String? postedPath;
    Map<String, dynamic>? posted;
    final client = api(panel: _panel(), onPost: (p, b) {
      postedPath = p;
      posted = b;
    });
    await http.runWithClient(() async {
      await openSheet(tester, client);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Tidak selesai'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Sesi Budi Santoso tidak selesai?'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, 'Tandai tidak selesai');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull); // no reason yet
      await tester.enterText(find.widgetWithText(TextField, 'Alasan tidak selesai').hitTestable().first, 'ab');
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull); // too short
      await tester.enterText(find.widgetWithText(TextField, 'Alasan tidak selesai').hitTestable().first, 'Klien cedera bahu');
      await tester.pump();
      await tester.tap(submit);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(postedPath, endsWith('/trainer/sessions/1/incomplete'));
      expect(posted, {'reason': 'Klien cedera bahu'});
    }, () => client);
  });

  testWidgets('a finished-without-completion session shows its reason and no action buttons', (tester) async {
    final client = api(
      panel: _panel(status: 'incomplete', reason: 'Klien cedera bahu', exercises: [
        {'exercise_id': 11, 'name': 'Bench Press', 'sets': 4, 'reps': '10', 'weight': null, 'rest_seconds': null, 'done': true},
      ]),
      sessions: [_session(1, 'Budi Santoso', status: 'incomplete')],
    );
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Alasan tidak selesai'), findsOneWidget);
      expect(find.text('Klien cedera bahu'), findsOneWidget);
      expect(find.text('Tutup'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Tidak selesai'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Selesai'), findsNothing);
    }, () => client);
  });

  testWidgets('a session-based (non workout) session does not open the panel', (tester) async {
    final client = api(panel: _panel(), sessions: [_session(1, 'Budi Santoso', mode: 'session')]);
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Latihan hari ini'), findsNothing);
    }, () => client);
  });

  testWidgets('each exercise has its own Mulai: starting one starts the session, Selesai ticks it', (tester) async {
    final posts = <String>[];
    final client = api(panel: _panel(status: 'scheduled'), onPost: (p, b) => posts.add(p));
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Mulai'), findsNWidgets(3)); // one per exercise
      expect(find.text('Berlangsung 00:00'), findsNothing);

      await tester.tap(find.text('Mulai').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(posts.single, endsWith('/trainer/sessions/1/start')); // the session itself was started
      expect(find.text('Berlangsung 00:00'), findsOneWidget);
      expect(find.text('Mulai'), findsNWidgets(2)); // the other two can still be started

      // finishing the running exercise ticks it off
      await tester.tap(find.widgetWithText(FilledButton, 'Selesai').first);
      await tester.pump();
      expect(find.text('1/3'), findsOneWidget);
      expect(find.textContaining('Berlangsung 0'), findsNothing);

      // a second exercise does not start the session again
      await tester.tap(find.text('Mulai').first);
      await tester.pump();
      expect(posts.length, 1);
      expect(find.textContaining('Berlangsung 0'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Selesai').first);
      await tester.pump();
      expect(find.text('2/3'), findsOneWidget);
    }, () => client);
  });

  testWidgets('the session card has a visible button to open the exercises, matching its status', (tester) async {
    final client = api(panel: _panel(status: 'in_progress'), sessions: [_session(1, 'Budi Santoso', status: 'in_progress'), _session(2, 'Citra Dewi', status: 'scheduled'), _session(3, 'Dedi Kosong', status: 'completed'), _session(4, 'Eka Sesi', mode: 'session', status: 'scheduled')]);
    await http.runWithClient(() async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Lanjutkan latihan'), findsOneWidget); // running workout session
      expect(find.text('Mulai latihan'), findsOneWidget); // scheduled workout session
      // finished sessions and session-based ones have no such button: only the two above
      expect(find.byIcon(Icons.fitness_center_rounded), findsWidgets);
      await tester.tap(find.text('Lanjutkan latihan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Latihan hari ini'), findsOneWidget);
      expect(find.text('Mulai'), findsNWidgets(3)); // every exercise has its own Mulai
    }, () => client);
  });

  testWidgets('the panel lets the trainer switch the plan day, then shows that day\'s exercises', (tester) async {
    var day = 4;
    final posts = <String, Map<String, dynamic>>{};
    final days = [
      {'id': 4, 'name': 'Push Day', 'day_number': 1, 'exercises': 3},
      {'id': 5, 'name': 'Pull Day', 'day_number': 2, 'exercises': 2},
    ];
    Map<String, dynamic> panel() => {
      ..._panel(status: 'in_progress', exercises: day == 4
          ? null
          : [
              {'exercise_id': 21, 'name': 'Barbell Row', 'sets': 4, 'reps': '10', 'weight': null, 'rest_seconds': 60, 'done': false},
              {'exercise_id': 22, 'name': 'Lat Pulldown', 'sets': 3, 'reps': '12', 'weight': null, 'rest_seconds': 60, 'done': false},
            ]),
      'workout_day': {'id': day, 'name': day == 4 ? 'Push Day' : 'Pull Day'},
      'days': days,
    };
    final client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        posts[p] = body;
        if (p.endsWith('/workout-day')) day = toNumInt(body['workout_day_id']);
        return http.Response('{"success":true,"message":"ok"}', 200, headers: _json);
      }
      if (p.endsWith('/workout')) return http.Response(jsonEncode({'success': true, 'data': panel()}), 200, headers: _json);
      if (p.endsWith('/trainer/sessions')) return http.Response(jsonEncode({'success': true, 'data': [_session(1, 'Budi Santoso', status: 'in_progress')]}), 200, headers: _json);
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Hari latihan'), findsOneWidget);
      expect(find.text('Bench Press'), findsOneWidget);
      await tester.tap(find.text('2. Pull Day'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(posts.keys.single, endsWith('/trainer/sessions/1/workout-day'));
      expect(posts.values.single, {'workout_day_id': 5});
      expect(find.text('Barbell Row'), findsOneWidget); // the panel reloaded with the new day
      expect(find.text('Bench Press'), findsNothing);
    }, () => client);
  });

  testWidgets('a finished session does not offer the day picker', (tester) async {
    final client = api(
      panel: {..._panel(status: 'completed'), 'days': [{'id': 4, 'name': 'Push Day', 'day_number': 1}, {'id': 5, 'name': 'Pull Day', 'day_number': 2}]},
      sessions: [_session(1, 'Budi Santoso', status: 'completed')],
    );
    await http.runWithClient(() async {
      await openSheet(tester, client);
      expect(find.text('Hari latihan'), findsNothing);
    }, () => client);
  });
}

int toNumInt(dynamic v) => v is int ? v : int.parse('$v');

List<Map<String, dynamic>> asListOf(dynamic v) => [for (final e in (v as List)) Map<String, dynamic>.from(e as Map)];
