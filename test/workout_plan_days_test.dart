import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/workout_plan_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

String _plan({int maxDays = 3}) => jsonEncode({
  'success': true,
  'data': {
    'has_plan': true,
    'is_workout': true,
    'days_per_week': 1,
    'max_days': maxDays,
    'total_sessions': 12,
    'weeks': 12,
    'package': 'PT Workout 12 Sesi',
    'member': {'name': 'Budi Santoso', 'avatar': null},
    'days': [
      {
        'id': 11,
        'name': 'Hari 1',
        'notes': '',
        'in_use': true, // a session already follows this day
        'exercises': [
          {'exercise_id': 'e1', 'name': 'Bench Press', 'sets': 4, 'reps': '8-10', 'rest': 90, 'notes': ''},
        ],
      },
    ],
  },
});

Widget _app() => MaterialApp(theme: buildTheme(Brightness.light), home: const WorkoutPlanEditorPage(subscriptionId: 7, memberName: 'Budi'));

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  MockClient api({int maxDays = 3, void Function(Map<String, dynamic>)? onSave}) => MockClient((req) async {
    final p = req.url.path;
    if (req.method == 'PUT' && p.endsWith('/trainer/workout-plans/7/plan')) {
      onSave?.call(jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response('{"success":true,"data":{}}', 200, headers: _json);
    }
    if (p.endsWith('/trainer/workout-plans/exercises')) return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    if (p.endsWith('/trainer/workout-plans/7')) return http.Response(_plan(maxDays: maxDays), 200, headers: _json);
    return http.Response('{"success":false}', 404, headers: _json);
  });

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Kelola hari'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(item));
    await _settle(tester);
  }

  testWidgets('the day bar menu adds days, new days save as id 0, the limit hides the option', (tester) async {
    tester.view.physicalSize = const Size(360, 800); // a narrow phone
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? saved;
    final client = api(onSave: (b) => saved = b);
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await _settle(tester);
      expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget); // fixed three-dot menu next to the day tabs
      expect(find.text('Tambah hari'), findsNothing); // no buttons crowding the tab strip

      await menu(tester, 'Tambah hari');
      expect(find.text('Hari 2'), findsWidgets);
      await menu(tester, 'Tambah hari');
      expect(find.text('Hari 3'), findsWidgets);

      // at the limit (3) the option is disabled and says why
      await tester.tap(find.byTooltip('Kelola hari'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Maksimal 3 hari'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await _settle(tester);
      final days = (saved!['days'] as List).cast<Map<String, dynamic>>();
      expect(days.map((d) => d['id']), [11, 0, 0]);
      expect(days.map((d) => d['name']), ['Hari 1', 'Hari 2', 'Hari 3']);
    }, () => client);
  });

  testWidgets('the menu removes a new day, but not the only day or a day a session uses', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = api();
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await _settle(tester);

      // a plan keeps at least one day
      await tester.tap(find.byTooltip('Kelola hari'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Plan minimal punya 1 hari'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 500));

      await menu(tester, 'Tambah hari'); // Hari 2 (new, unused) is selected now
      await menu(tester, 'Hapus hari ini');
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await _settle(tester);
      expect(find.text('Hari 2'), findsNothing); // gone again

      // Hari 1 is used by a session: the entry is disabled with the reason
      await menu(tester, 'Tambah hari');
      await tester.tap(find.text('Hari 1').first);
      await _settle(tester);
      await tester.tap(find.byTooltip('Kelola hari'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Sudah dipakai sesi'), findsOneWidget);
    }, () => client);
  });

  testWidgets('the limit comes from the server', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = api(maxDays: 1);
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await _settle(tester);
      await tester.tap(find.byTooltip('Kelola hari'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Maksimal 1 hari'), findsOneWidget);
    }, () => client);
  });
}
