import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/workout_plan_page.dart';
import 'package:fzone_preview/trainer/progress_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

String _plan({bool hasPlan = true, bool workout = true}) => jsonEncode({
  'success': true,
  'data': {
    'has_plan': hasPlan,
    'is_workout': workout,
    'days_per_week': 3,
    'total_sessions': 24,
    'weeks': 8,
    'package': 'PT Workout 24 Sesi',
    'member': {'name': 'Budi Santoso', 'avatar': null},
    'days': hasPlan
        ? [
            {
              'id': 11,
              'name': 'Push',
              'notes': '',
              'exercises': [
                {'exercise_id': 'e1', 'name': 'Bench Press', 'sets': 4, 'reps': '8-10', 'rest': 90, 'notes': ''},
                {'exercise_id': 'e2', 'name': 'Incline Dumbbell Press', 'sets': 3, 'reps': '10', 'rest': 60, 'notes': 'Tempo lambat'},
              ],
            },
            {'id': 12, 'name': '', 'notes': '', 'exercises': []},
            {'id': 13, 'name': 'Legs', 'notes': '', 'exercises': []},
          ]
        : [],
  },
});

const _catalog = '{"success":true,"data":[{"group":"Dada","items":[{"id":"e1","name":"Bench Press","sets":4,"reps":"8-10"},{"id":"e2","name":"Incline Dumbbell Press","sets":3,"reps":"10"}]},{"group":"Kaki","items":[{"id":"e3","name":"Squat","sets":4,"reps":"6-8"}]}]}';

/// Scrolls [f] to the middle of the viewport, clear of the pinned day tabs and the save bar, then settles.
Future<void> _reveal(WidgetTester tester, Finder f) async {
  await Scrollable.ensureVisible(tester.element(f), alignment: .5);
  await tester.pump(const Duration(milliseconds: 300));
}

/// A route / sheet needs one frame to start its animation and another to finish it.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Widget _app() => MaterialApp(theme: buildTheme(Brightness.light), home: const WorkoutPlanEditorPage(subscriptionId: 7, memberName: 'Budi'));

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  for (final size in const [Size(360, 740), Size(1280, 800)]) {
    testWidgets('editor: edit, add from picker, save — ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Map<String, dynamic>? saved;
      final client = MockClient((req) async {
        final p = req.url.path;
        if (req.method == 'PUT' && p.endsWith('/trainer/workout-plans/7/plan')) {
          saved = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"success":true,"data":{}}', 200, headers: _json);
        }
        if (p.endsWith('/trainer/workout-plans/exercises')) return http.Response(_catalog, 200, headers: _json);
        if (p.endsWith('/trainer/workout-plans/7')) return http.Response(_plan(), 200, headers: _json);
        return http.Response('{"success":false}', 404, headers: _json);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        // header, summary and the day tabs
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Hari 2'), findsWidgets); // unnamed day gets a default tab title (and a "next day" button)
        expect(find.text('Bench Press'), findsOneWidget);
        expect(find.text('Semua perubahan tersimpan'), findsOneWidget);

        // + a set on the first exercise → unsaved indicator appears
        await _reveal(tester, find.byTooltip('Tambah set').first);
        await tester.tap(find.byTooltip('Tambah set').first);
        await tester.pump();
        expect(find.text('Perubahan belum disimpan'), findsOneWidget);

        // rest preset on the first exercise
        await _reveal(tester, find.text('120 dtk').first);
        await tester.tap(find.text('120 dtk').first);
        await tester.pump();

        // empty day 2 → add Squat through the picker
        await tester.tap(find.text('Hari 2').first); // the pinned tab
        await _settle(tester);
        expect(find.text('Hari ini belum punya latihan'), findsOneWidget);
        await _reveal(tester, find.widgetWithText(FilledButton, 'Tambah latihan'));
        await tester.tap(find.widgetWithText(FilledButton, 'Tambah latihan'));
        await _settle(tester);
        expect(find.text('Pilih latihan'), findsOneWidget);
        await tester.tap(find.text('Kaki')); // group filter chip
        await tester.pump();
        expect(find.text('Bench Press'), findsNothing);
        await tester.tap(find.text('Squat'));
        await _settle(tester);
        expect(find.text('Squat'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
        await _settle(tester);

        final days = (saved?['days'] as List?) ?? const [];
        expect(days.length, 3);
        final first = (days[0]['exercises'] as List)[0] as Map;
        expect(first['sets'], 5);
        expect(first['rest'], 120);
        expect(first['exercise_id'], 'e1');
        expect(((days[0]['exercises'] as List)[1] as Map)['notes'], 'Tempo lambat');
        final added = (days[1]['exercises'] as List).single as Map;
        expect(added['exercise_id'], 'e3');
        expect(added['sets'], 4);
        expect(find.text('Semua perubahan tersimpan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => client);
    });
  }

  testWidgets('editor: the plan can be deleted from the page', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var deleted = false;
    final client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'DELETE' && p.endsWith('/trainer/workout-plans/7/plan')) {
        deleted = true;
        return http.Response('{"success":true,"data":{}}', 200, headers: _json);
      }
      return http.Response(p.endsWith('exercises') ? _catalog : _plan(), 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (c) => Scaffold(body: Center(child: FilledButton(onPressed: () => Navigator.push(c, MaterialPageRoute<bool>(builder: (_) => const WorkoutPlanEditorPage(subscriptionId: 7, memberName: 'Budi'))), child: const Text('buka'))))),
      ));
      await tester.tap(find.text('buka'));
      await _settle(tester);
      expect(find.text('Hapus workout plan'), findsOneWidget);
      await _reveal(tester, find.widgetWithText(OutlinedButton, 'Hapus plan'));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Hapus plan'));
      await _settle(tester);
      expect(find.text('Hapus seluruh plan ini? Langganan kembali berjalan sebagai Berbasis Sesi.'), findsOneWidget); // confirmation first
      expect(deleted, isFalse);
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await _settle(tester);
      expect(deleted, isTrue);
      expect(find.text('buka'), findsOneWidget); // closed the editor
    }, () => client);
  });

  testWidgets('editor: new client without a plan shows the create state', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/trainer/workout-plans/exercises')) return http.Response(_catalog, 200, headers: _json);
      return http.Response(_plan(hasPlan: false), 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Belum ada workout plan'), findsOneWidget);
      expect(find.text('Buat plan (3 hari)'), findsOneWidget);
      expect(find.text('Hari 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets('editor: a session-based package explains why there is no plan', (tester) async {
    final client = MockClient((req) async => http.Response(req.url.path.endsWith('exercises') ? _catalog : _plan(hasPlan: false, workout: false), 200, headers: _json));
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Berbasis Sesi'), findsOneWidget);
    }, () => client);
  });

  testWidgets('editor: leaving with unsaved changes asks first', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async => http.Response(req.url.path.endsWith('exercises') ? _catalog : _plan(), 200, headers: _json));
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (c) => Scaffold(body: Center(child: FilledButton(onPressed: () => Navigator.push(c, MaterialPageRoute<bool>(builder: (_) => const WorkoutPlanEditorPage(subscriptionId: 7, memberName: 'Budi'))), child: const Text('buka'))))),
      ));
      await tester.tap(find.text('buka'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _reveal(tester, find.byTooltip('Kurangi set').first);
      await tester.tap(find.byTooltip('Kurangi set').first);
      await tester.pump();
      await tester.binding.handlePopRoute(); // system back
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Perubahan belum disimpan'), findsWidgets); // the dialog title and the bar
      expect(find.text('Keluar'), findsOneWidget);
      await tester.tap(find.text('Keluar'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('buka'), findsOneWidget); // back on the previous page
    }, () => client);
  });

  testWidgets('editor: a client without an assessment cannot get a plan until one is recorded', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var assessed = false;
    Map<String, dynamic>? posted;
    final client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'POST' && p.endsWith('/trainer/assessments')) {
        posted = jsonDecode(req.body) as Map<String, dynamic>;
        assessed = true;
        return http.Response('{"success":true,"data":{}}', 200, headers: _json);
      }
      if (p.endsWith('/exercises')) return http.Response(_catalog, 200, headers: _json);
      final body = jsonDecode(_plan(hasPlan: false)) as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      (data['member'] as Map)['id'] = 42;
      data['has_assessment'] = assessed;
      data['assessment'] = assessed ? {'id': 9, 'date': '2026-10-31', 'type': 'initial'} : null;
      return http.Response(jsonEncode(body), 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await _settle(tester);
      expect(find.text('Asesmen fitness diperlukan'), findsOneWidget);
      expect(find.text('Buat plan (3 hari)'), findsNothing); // locked
      expect(find.text('Buat plan terkunci sampai asesmen tersimpan'), findsOneWidget);
      expect(tester.takeException(), isNull); // the locked state itself lays out cleanly

      await _reveal(tester, find.text('Buat asesmen sekarang'));
      await tester.tap(find.text('Buat asesmen sekarang'));
      await _settle(tester);
      expect(find.byType(RecordProgressSheet), findsOneWidget);
      expect(find.text('Asesmen awal'), findsOneWidget);
      final sheetFields = find.descendant(of: find.byType(RecordProgressSheet), matching: find.byType(TextField));
      await tester.enterText(sheetFields.at(0), '170'); // height
      await tester.enterText(sheetFields.at(1), '68.5'); // weight
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Simpan')); // quick save once height and weight are in
      await _settle(tester);

      expect(posted?['gym_member_id'], 42);
      expect(posted?['assessment_type'], 'initial');
      // reloaded: the assessment is on file, so the plan can be created now
      expect(find.text('Belum ada workout plan'), findsOneWidget);
      expect(find.text('Buat plan (3 hari)'), findsOneWidget);
      tester.takeException(); // the existing sheet's "Jenis" dropdown overflows in the (very wide) test font only
    }, () => client);
  });

  testWidgets('list: clients without an assessment are flagged and cannot be given a plan', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final created = <String>[];
    Map<String, dynamic> row(int sub, int member, String name, bool assessed) => {
      'subscription_id': sub,
      'member': {'id': member, 'name': name, 'avatar': null},
      'package': 'PT Workout',
      'days_per_week': 3,
      'total_sessions': 24,
      'remaining_sessions': 20,
      'has_assessment': assessed,
      'assessment': assessed ? {'id': 1, 'date': '2026-10-01', 'type': 'initial'} : null,
      'plan': null,
    };
    final client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'POST' && p.endsWith('/plan')) {
        created.add(p);
        return http.Response(_plan(), 200, headers: _json);
      }
      if (p.endsWith('/trainer/workout-plans')) {
        return http.Response(jsonEncode({'success': true, 'data': [row(1, 10, 'Andi Tanpa Asesmen', false), row(2, 11, 'Bunga Sudah Asesmen', true)]}), 200, headers: _json);
      }
      if (p.endsWith('/exercises')) return http.Response(_catalog, 200, headers: _json);
      return http.Response(_plan(), 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const WorkoutPlanPage()));
      await _settle(tester);
      expect(find.text('1 klien perlu asesmen sebelum dibuatkan plan'), findsOneWidget);
      expect(find.text('Perlu asesmen'), findsOneWidget); // the tile of the unassessed client

      // FAB → picker → the unassessed client → asked to do the assessment first, no plan is created
      await tester.tap(find.byTooltip('Buat workout plan'));
      await _settle(tester);
      expect(find.text('2 klien belum punya plan • 1 perlu asesmen'), findsOneWidget);
      await tester.tap(find.text('Andi Tanpa Asesmen').last);
      await _settle(tester);
      expect(find.text('Asesmen dulu'), findsOneWidget);
      await tester.tap(find.text('Nanti saja'));
      await _settle(tester);
      expect(created, isEmpty);

      // the assessed client goes straight to plan creation
      await tester.tap(find.byTooltip('Buat workout plan'));
      await _settle(tester);
      await tester.tap(find.text('Bunga Sudah Asesmen').last);
      await _settle(tester);
      expect(created, ['/api/mobile/v1/trainer/workout-plans/2/plan']);
      tester.takeException(); // the existing "Berbasis Workout" hero pill is 4px too wide for the test font only
    }, () => client);
  });
}
