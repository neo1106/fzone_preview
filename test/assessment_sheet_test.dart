import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/assessment_sheet.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

Widget _host({String type = 'initial', void Function(bool?)? onResult}) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Builder(
    builder: (c) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () async {
            final r = await showModalBottomSheet<bool>(context: c, isScrollControlled: true, showDragHandle: true, builder: (_) => RecordProgressSheet(memberId: 42, name: 'Budi Santoso', initialType: type));
            onResult?.call(r);
          },
          child: const Text('buka'),
        ),
      ),
    ),
  ),
);

/// A route / sheet needs one frame to start its animation and another to finish it.
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

/// Scrolls [f] into view inside the sheet, clear of the footer.
Future<void> _show(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .4);
  await t.pump(const Duration(milliseconds: 250));
}

Future<void> _type(WidgetTester t, String label, String value) async {
  final f = find.widgetWithText(TextField, label);
  await _show(t, f);
  await t.enterText(f, value);
  await t.pump();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _show(t, f);
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 250));
}

Future<void> _next(WidgetTester t) async {
  await t.tap(find.widgetWithText(FilledButton, 'Lanjut'));
  await _settle(t);
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('sheet: needs height and weight, shows BMI, and saves everything entered across the steps', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? posted;
    bool? result;
    final client = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/trainer/assessments')) {
        posted = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{"success":true,"data":{"id":5}}', 201, headers: _json);
      }
      return http.Response('{"success":false}', 404, headers: _json);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(_host(onResult: (r) => result = r));
      await tester.tap(find.text('buka'));
      await _settle(tester);
      expect(find.text('Asesmen awal'), findsOneWidget);
      expect(find.textContaining('Budi Santoso'), findsOneWidget);

      // step 1: cannot move on without height and weight
      await _next(tester);
      expect(find.text('50–300 cm'), findsOneWidget);
      expect(find.text('20–500 kg'), findsOneWidget);
      expect(find.textContaining('1/6 Dasar'), findsOneWidget); // still on step 1

      final fields = find.descendant(of: find.byType(RecordProgressSheet), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '170');
      await tester.enterText(fields.at(1), '70');
      await tester.pump();
      expect(find.text('24.2'), findsOneWidget); // BMI 70 / 1.7²
      expect(find.text('Normal'), findsOneWidget);
      expect(find.textContaining('Berat ideal untuk tinggi ini: 53.5–72.0 kg'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Pria'));

      // step 2: composition and vitals, with a live blood-pressure verdict
      await _next(tester);
      await _type(tester, 'Lemak tubuh', '22,5');
      await _type(tester, 'Tekanan darah atas', '118');
      await _type(tester, 'Tekanan darah bawah', '76');
      expect(find.text('Tekanan darah 118/76'), findsOneWidget);

      // step 3: girth, with the waist/hip ratio
      await _next(tester);
      await _type(tester, 'Pinggang', '84');
      await _type(tester, 'Pinggul', '98');
      expect(find.text('Rasio pinggang-pinggul 0.86'), findsOneWidget);

      // step 4: fitness tests and levels
      await _next(tester);
      await _type(tester, 'Push-up maksimal', '25');
      await _type(tester, 'Sit & reach', '-4.5');
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Menengah'));

      // step 5: lifestyle and health history
      await _next(tester);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Tidak aktif'));
      await _tap(tester, find.widgetWithText(ChoiceChip, '3'));
      await _tap(tester, find.widgetWithText(ChoiceChip, '60 mnt'));
      await _tap(tester, find.byType(SwitchListTile));
      await _type(tester, 'Kondisi kesehatan', 'Asma ringan');

      // step 6: goals, notes and the summary
      await _next(tester);
      await _tap(tester, find.widgetWithText(FilterChip, 'Kekuatan'));
      await _tap(tester, find.widgetWithText(FilterChip, 'Turun berat badan'));
      await _type(tester, 'Catatan trainer', 'Teknik squat perlu dikoreksi');
      expect(find.textContaining('BMI 24.2 • Normal'), findsOneWidget);
      expect(find.textContaining('data tambahan'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan asesmen'));
      await _settle(tester);

      expect(posted, isNotNull);
      final p = posted!;
      expect(p['gym_member_id'], 42);
      expect(p['assessment_type'], 'initial');
      expect(p['height'], 170);
      expect(p['weight'], 70);
      expect(p['gender'], 'male');
      expect(p['body_fat_percentage'], 22.5);
      expect(p['blood_pressure_systolic'], 118);
      expect(p['blood_pressure_diastolic'], 76);
      expect(p['waist_circumference'], 84);
      expect(p['push_ups_max'], 25);
      expect(p['sit_and_reach'], -4.5);
      expect(p['strength_level'], 'intermediate');
      expect(p['activity_level'], 'sedentary');
      expect(p['available_days_per_week'], 3);
      expect(p['preferred_session_duration'], 60);
      expect(p['smokes'], true);
      expect(p['health_conditions'], 'Asma ringan');
      expect(p['fitness_goals'], ['weight_loss', 'strength']); // in the app's fixed order
      expect(p['trainer_notes'], 'Teknik squat perlu dikoreksi');
      expect(p.containsKey('vo2_max'), isFalse); // untouched optional fields are not sent
      expect(p.containsKey('medications'), isFalse);
      expect(result, isTrue); // the caller is told it was saved
      expect(find.text('Asesmen awal'), findsNothing); // sheet closed
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets('sheet: a progress sheet is titled for progress and a minimal save sends only the basics', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? posted;
    final client = MockClient((req) async {
      posted = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response('{"success":true,"data":{}}', 201, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(_host(type: 'progress'));
      await tester.tap(find.text('buka'));
      await _settle(tester);
      expect(find.text('Catat progres'), findsOneWidget);
      final fields = find.descendant(of: find.byType(RecordProgressSheet), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '165');
      await tester.enterText(fields.at(1), '58.5');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Simpan')); // save from any step once the basics are valid
      await _settle(tester);
      expect(posted?['assessment_type'], 'progress');
      expect(posted?['height'], 165);
      expect(posted?['weight'], 58.5);
      expect(posted?.keys.toSet(), {'gym_member_id', 'assessment_type', 'assessment_date', 'height', 'weight', 'smokes'});
    }, () => client);
  });

  testWidgets('sheet: closing with unsaved input asks first', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.tap(find.text('buka'));
    await _settle(tester);

    // nothing typed yet: closes straight away
    await tester.tap(find.byTooltip('Tutup'));
    await _settle(tester);
    expect(find.text('Asesmen awal'), findsNothing);

    await tester.tap(find.text('buka'));
    await _settle(tester);
    await tester.enterText(find.descendant(of: find.byType(RecordProgressSheet), matching: find.byType(TextField)).first, '171');
    await tester.pump();
    await tester.tap(find.byTooltip('Tutup'));
    await _settle(tester);
    expect(find.text('Buang isian?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await _settle(tester);
    expect(find.text('Asesmen awal'), findsOneWidget); // still open, input kept

    await tester.tap(find.byTooltip('Tutup'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Buang'));
    await _settle(tester);
    expect(find.text('Asesmen awal'), findsNothing);
  });

  test('detail groups: labels, units, levels and empty groups', () {
    final groups = assessmentDetailGroups({
      'waist_circumference': 84.5,
      'push_ups_max': 25,
      'single_leg_stand_left': 42,
      'strength_level': 'intermediate',
      'activity_level': 'moderately_active',
      'smokes': false,
      'available_days_per_week': 3,
      'health_conditions': 'Asma ringan',
      'body_fat_percentage': 20, // shown in the measurements tiles instead
    });
    final byTitle = {for (final g in groups) g.$1: {for (final r in g.$4) r.$1: r.$2}};
    expect(byTitle['Lingkar tubuh'], {'Pinggang': '84.5 cm'});
    expect(byTitle['Kebugaran']?['Push-up maksimal'], '25 kali');
    expect(byTitle['Kebugaran']?['Satu kaki kiri'], '42 detik');
    expect(byTitle['Kebugaran']?['Level kekuatan'], 'Menengah');
    expect(byTitle['Gaya hidup']?['Aktivitas harian'], 'Sedang');
    expect(byTitle['Gaya hidup']?['Merokok'], 'Tidak');
    expect(byTitle['Gaya hidup']?['Bisa berlatih'], '3 hari / minggu');
    expect(byTitle['Riwayat kesehatan'], {'Kondisi kesehatan': 'Asma ringan'});
    expect(byTitle.containsKey('Komposisi & vital'), isFalse); // only keys already shown elsewhere
    expect(byTitle.containsKey('Target berikutnya'), isFalse); // nothing recorded
    expect(assessmentGoalLabel('weight_loss'), 'Turun berat badan');
    expect(assessmentGoalLabel('unknown_goal'), 'unknown_goal');
  });
}
