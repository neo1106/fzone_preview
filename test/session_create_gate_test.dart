import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/assessment_sheet.dart';
import 'package:fzone_preview/trainer/sessions_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

Map<String, dynamic> _client(int id, String name, bool? assessed) => {
  'id': id,
  'name': name,
  'member_code': 'M$id',
  'avatar': null,
  'has_assessment': ?assessed,
};

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('create session: only assessed clients are offered; the others can be assessed on the spot', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? assessmentPosted;
    final client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'POST' && p.endsWith('/trainer/assessments')) {
        assessmentPosted = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{"success":true,"data":{"id":9}}', 201, headers: _json);
      }
      if (p.endsWith('/trainer/clients')) {
        return http.Response(jsonEncode({'success': true, 'data': [_client(1, 'Andi Terasesmen', true), _client(2, 'Bunga Terasesmen', true), _client(3, 'Citra Belum', false)]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await _settle(tester);
      await tester.tap(find.byTooltip('Buat sesi'));
      await _settle(tester);
      expect(find.text('Buat sesi baru'), findsOneWidget);
      await tester.tap(find.text('Pilih klien'));
      await _settle(tester);

      // the picker: assessed clients only, with a note about the rest
      expect(find.text('2 klien sudah diasesmen'), findsOneWidget);
      expect(find.text('Andi Terasesmen'), findsOneWidget);
      expect(find.text('Bunga Terasesmen'), findsOneWidget);
      expect(find.text('Citra Belum'), findsNothing);
      expect(find.text('1 klien belum diasesmen dan tidak ditampilkan'), findsOneWidget);

      // the unassessed ones are one tap away, each marked as needing an assessment
      await tester.tap(find.text('Lihat'));
      await _settle(tester);
      expect(find.text('Belum diasesmen'), findsOneWidget);
      expect(find.text('Citra Belum'), findsOneWidget);
      expect(find.text('Andi Terasesmen'), findsNothing);
      expect(find.text('Buat asesmen'), findsOneWidget);

      // record the initial assessment; the client is then picked straight away
      await tester.tap(find.text('Citra Belum'));
      await _settle(tester);
      expect(find.byType(RecordProgressSheet), findsOneWidget);
      final fields = find.descendant(of: find.byType(RecordProgressSheet), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '168');
      await tester.enterText(fields.at(1), '61');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Simpan'));
      await _settle(tester);

      expect(assessmentPosted?['gym_member_id'], 3);
      expect(assessmentPosted?['assessment_type'], 'initial');
      expect(find.text('Pilih klien'), findsNothing); // the create sheet now shows the picked client…
      expect(find.text('Citra Belum'), findsOneWidget); // …and it is Citra
    }, () => client);
  });

  testWidgets('create session: when nobody is assessed yet the picker says so', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/trainer/clients')) {
        return http.Response(jsonEncode({'success': true, 'data': [_client(3, 'Citra Belum', false)]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await _settle(tester);
      await tester.tap(find.byTooltip('Buat sesi'));
      await _settle(tester);
      await tester.tap(find.text('Pilih klien'));
      await _settle(tester);
      expect(find.text('Belum ada klien yang sudah diasesmen.'), findsOneWidget);
      expect(find.text('1 klien belum diasesmen dan tidak ditampilkan'), findsOneWidget);
      expect(find.text('Citra Belum'), findsNothing);
    }, () => client);
  });

  testWidgets('create session: an older server without the has_assessment flag still lists everyone', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/trainer/clients')) {
        return http.Response(jsonEncode({'success': true, 'data': [_client(1, 'Andi Lama', null)]}), 200, headers: _json);
      }
      return http.Response('{"success":true,"data":[]}', 200, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SessionsPage())));
      await _settle(tester);
      await tester.tap(find.byTooltip('Buat sesi'));
      await _settle(tester);
      await tester.tap(find.text('Pilih klien'));
      await _settle(tester);
      expect(find.text('Andi Lama'), findsOneWidget);
    }, () => client);
  });
}
