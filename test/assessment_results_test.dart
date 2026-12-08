import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/assessment_results_page.dart';
import 'package:fzone_preview/member/progress_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

final _list = [
  {'id': 12, 'assessment_type': 'progress', 'assessment_date': '2026-10-31', 'trainer_name': 'Coach Vino', 'weight': '74.50', 'bmi': '25.78', 'feedback': 'Naikkan beban 5%'},
  {'id': 9, 'assessment_type': 'initial', 'assessment_date': '2026-09-01', 'trainer_name': 'Coach Vino', 'weight': '78.00', 'bmi': '26.99', 'feedback': 'Mulai kardio ringan'},
];

final _detail = {
  'id': 12,
  'assessment_type': 'progress',
  'assessment_date': '2026-10-31',
  'trainer': {'id': 3, 'name': 'Coach Vino', 'photo': null},
  'body_metrics': {'height': '170.00', 'weight': '74.50', 'bmi': '25.78', 'body_fat_percentage': '23.50', 'muscle_mass_percentage': '38.00', 'resting_heart_rate': 66, 'blood_pressure_systolic': 118, 'blood_pressure_diastolic': 76},
  'goals': ['weight_loss', 'strength'],
  'details': {'push_ups_max': 22, 'single_leg_stand_left': 42, 'strength_level': 'intermediate', 'activity_level': 'moderately_active', 'smokes': false, 'health_conditions': 'Asma ringan', 'waist_circumference': '86.00'},
  'changes': {
    'weight': {'from': 78.0, 'to': 74.5, 'delta': -3.5},
    'body_fat_percentage': {'from': 26.0, 'to': 23.5, 'delta': -2.5},
    'muscle_mass_percentage': {'from': 37.0, 'to': 36.0, 'delta': -1.0},
  },
  'recommendations': 'Naikkan beban 5%',
  'feedback': 'Naikkan beban 5%',
};

MockClient _api({List<Map<String, dynamic>>? list}) => MockClient((req) async {
  final p = req.url.path;
  if (p.endsWith('/member/assessments/results')) return http.Response(jsonEncode({'success': true, 'data': list ?? _list}), 200, headers: _json);
  if (p.contains('/member/assessments/results/')) return http.Response(jsonEncode({'success': true, 'data': _detail}), 200, headers: _json);
  if (p.endsWith('/member/progress')) return http.Response(jsonEncode({'success': true, 'data': {}}), 200, headers: _json);
  return http.Response('{"success":true,"data":[]}', 200, headers: _json);
});

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _show(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('results: latest assessment on top, the full list below, detail on tap', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = _api();
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AssessmentResultsPage()));
      await _settle(tester);

      expect(find.text('Perjalanan kebugaranmu'), findsOneWidget);
      expect(find.text('2 asesmen'), findsOneWidget);
      expect(find.text('74.5'), findsOneWidget); // latest weight in the hero
      expect(find.text('25.8'), findsWidgets); // BMI ring (and the timeline entry)
      expect(find.textContaining('−3.5 kg sejak'), findsOneWidget); // change since the first assessment
      expect(find.textContaining('Berat berlebih'), findsWidgets); // BMI 25.8, Indonesian category
      expect(find.text('Overweight'), findsNothing);
      expect(find.text('Riwayat asesmen (2)'), findsOneWidget);
      await _show(tester, find.text('Asesmen awal'));
      expect(find.text('78 kg'), findsOneWidget); // timeline: the first assessment

      // open the newest one from its tile
      await _show(tester, find.text('Progres').first);
      await tester.tap(find.text('Progres').first);
      await _settle(tester);
      expect(find.text('Detail Asesmen'), findsOneWidget);
      expect(find.text('Dinilai oleh'), findsOneWidget);
      expect(find.text('Coach Vino'), findsOneWidget);
      await _show(tester, find.text('Ringkasan tubuh'));
      expect(find.text('118/76'), findsOneWidget);
      expect(find.text('Normal'), findsWidgets); // blood pressure verdict
    }, () => client);
  });

  testWidgets('detail: changes with verdicts, fitness and lifestyle data, goals and the trainer\'s recommendation', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = _api();
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AssessmentResultDetailPage(id: 12)));
      await _settle(tester);

      await _show(tester, find.text('Perubahan dari asesmen sebelumnya'));
      expect(find.text('−3.5 kg'), findsOneWidget); // weight
      expect(find.text('78 kg → 74.5 kg'), findsOneWidget);
      expect(find.text('−2.5 %'), findsOneWidget); // body fat down = good
      expect(find.text('−1 %'), findsOneWidget); // muscle down = bad
      final fat = tester.widget<Icon>(find.descendant(of: find.ancestor(of: find.text('−2.5 %'), matching: find.byType(Row)).first, matching: find.byIcon(Icons.arrow_downward_rounded)).first);
      final muscle = tester.widget<Icon>(find.descendant(of: find.ancestor(of: find.text('−1 %'), matching: find.byType(Row)).first, matching: find.byIcon(Icons.arrow_downward_rounded)).first);
      expect(fat.color, isNot(equals(muscle.color))); // good vs bad are coloured differently

      await _show(tester, find.text('Level kebugaran'));
      expect(find.text('Kekuatan'), findsWidgets);
      expect(find.text('Menengah'), findsOneWidget); // strength level as a meter
      expect(find.text('Level kekuatan'), findsNothing); // not repeated as a plain row
      await _show(tester, find.text('Kebugaran'));
      expect(find.text('22 kali'), findsOneWidget);
      expect(find.text('42 detik'), findsOneWidget);
      await _show(tester, find.text('Gaya hidup'));
      expect(find.text('Sedang'), findsWidgets);
      expect(find.text('Tidak'), findsOneWidget); // smokes: no
      await _show(tester, find.text('Asma ringan'));

      await _show(tester, find.text('Tujuan kamu'));
      expect(find.text('Turun berat badan'), findsOneWidget);
      expect(find.text('Kekuatan'), findsWidgets); // a goal chip, and the strength meter

      await _show(tester, find.text('Rekomendasi'));
      expect(find.text('Naikkan beban 5%'), findsOneWidget);
      expect(find.textContaining('Catatan trainer'), findsNothing); // private notes are never shown
    }, () => client);
  });

  testWidgets('results: nothing recorded yet explains where results come from', (tester) async {
    final client = _api(list: []);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AssessmentResultsPage()));
      await _settle(tester);
      expect(find.text('Belum ada hasil asesmen'), findsOneWidget);
      expect(find.textContaining('dilakukan oleh trainer'), findsOneWidget);
    }, () => client);
  });

  testWidgets('progress page links to the full assessment results', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = _api();
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const ProgressPage()));
      await _settle(tester);
      expect(find.text('Hasil asesmen lengkap'), findsOneWidget);
      await tester.tap(find.text('Hasil asesmen lengkap'));
      await _settle(tester);
      expect(find.text('Hasil Asesmen'), findsOneWidget);
      expect(find.text('Perjalanan kebugaranmu'), findsOneWidget);
    }, () => client);
  });
}
