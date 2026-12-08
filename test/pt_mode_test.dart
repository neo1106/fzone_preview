import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/pay_sheet.dart';
import 'package:fzone_preview/member/private_training_page.dart';
import 'package:fzone_preview/member/pt_package_card.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

Map<String, dynamic> _active({String mode = 'session', Map<String, dynamic>? plan, bool withMode = true}) => {
  'id': 7,
  'package': {
    'id': 1,
    'name': 'PT 12 Sesi',
    'sessions_count': 12,
    if (withMode) ...{'training_mode': mode, 'training_mode_label': mode == 'workout' ? 'Berbasis Workout' : 'Berbasis Sesi', 'sessions_per_week': mode == 'workout' ? 3 : null},
  },
  'trainer': {'id': 3, 'name': 'Coach Vino', 'photo': null},
  'start_date': '2026-10-01',
  'end_date': '2026-12-31',
  'sessions_total': 12,
  'sessions_completed': 4,
  'sessions_remaining': 8,
  if (withMode) 'workout_plan': plan,
};

MockClient _api(Map<String, dynamic> active, {List<Map<String, dynamic>> others = const []}) => MockClient((req) async {
  final p = req.url.path;
  if (p.endsWith('/private-training/dashboard')) {
    return http.Response(jsonEncode({'success': true, 'data': {'has_subscription': true, 'active_subscription': active}}), 200, headers: _json);
  }
  if (p.endsWith('/private-training/subscriptions')) {
    return http.Response(jsonEncode({'success': true, 'data': [active, ...others]}), 200, headers: _json);
  }
  return http.Response('{"success":true,"data":[]}', 200, headers: _json);
});

Future<void> _open(WidgetTester t, MockClient client) async {
  t.view.physicalSize = const Size(400, 1000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const PrivateTrainingPage()));
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('workout package with a plan: explains workout based, plan, and 1 meeting = 1 plan day', (tester) async {
    final client = _api(_active(mode: 'workout', plan: {'has_plan': true, 'days': 3, 'exercises': 12}));
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('Berbasis Workout'), findsOneWidget); // pill on the hero
      expect(find.text('Paket Berbasis Workout'), findsOneWidget); // the explanation card
      expect(find.text('Plan siap'), findsOneWidget);
      expect(find.text('3 hari latihan • 12 latihan sudah disusun trainer.'), findsOneWidget);
      expect(find.text('1 pertemuan = 1 sesi = 1 hari latihan'), findsOneWidget);
      expect(find.textContaining('3 hari latihan yang diulang tiap minggu'), findsOneWidget);
      expect(find.text('Kuota 12 sesi'), findsOneWidget);
      expect(find.textContaining('Sisa saat ini: 8 sesi'), findsOneWidget);
    }, () => client);
  });

  testWidgets('workout package without a plan yet says the trainer is still making it', (tester) async {
    final client = _api(_active(mode: 'workout', plan: {'has_plan': false, 'days': 0, 'exercises': 0}));
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('Plan belum ada'), findsOneWidget);
      expect(find.textContaining('Trainer sedang menyusun workout plan Anda'), findsOneWidget);
      expect(find.text('Plan siap'), findsNothing);
    }, () => client);
  });

  testWidgets('session package: explains the quota and that the trainer decides the content', (tester) async {
    final client = _api(_active());
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('Berbasis Sesi'), findsOneWidget);
      expect(find.text('Paket Berbasis Sesi'), findsOneWidget);
      expect(find.text('Isi latihan diatur trainer'), findsOneWidget);
      expect(find.text('Kuota 12 sesi'), findsOneWidget);
      expect(find.textContaining('workout plan', skipOffstage: false), findsNothing);
    }, () => client);
  });

  testWidgets('other active packages carry their mode too', (tester) async {
    final other = _active(mode: 'workout', plan: {'has_plan': false, 'days': 0, 'exercises': 0})
      ..['id'] = 8
      ..['package'] = {'id': 2, 'name': 'PT Workout 24', 'sessions_count': 24, 'training_mode': 'workout', 'training_mode_label': 'Berbasis Workout', 'sessions_per_week': 2}
      ..['status'] = 'active'
      ..['trainer'] = {'id': 4, 'name': 'Coach Rina', 'avatar': null};
    final client = _api(_active(), others: [other]);
    await http.runWithClient(() async {
      await _open(tester, client);
      await tester.scrollUntilVisible(find.text('PT Workout 24'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('PT Workout 24'), findsOneWidget);
      expect(find.text('Berbasis Workout'), findsOneWidget); // the chip on that tile (the active one is session based)
    }, () => client);
  });

  testWidgets('an older server that does not send the mode shows nothing about it', (tester) async {
    final client = _api(_active(withMode: false));
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('PT 12 Sesi'), findsOneWidget);
      expect(find.textContaining('Berbasis', skipOffstage: false), findsNothing);
      expect(find.text('Kuota 12 sesi'), findsNothing);
    }, () => client);
  });

  testWidgets('purchase card states the mode before buying', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async => http.Response('{"success":true,"data":[]}', 200, headers: _json));
    Future<void> show(String mode) async {
      final product = Product(kind: ProductKind.personalTraining, id: 1, name: 'PT Paket', price: 1200000, raw: {
        'sessions_count': 12,
        'validity_days': 60,
        'training_mode': mode,
        'training_mode_label': mode == 'workout' ? 'Berbasis Workout' : 'Berbasis Sesi',
      });
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: SingleChildScrollView(child: PtPackageCard(product: product, onBought: () {})))));
      await tester.pump(const Duration(milliseconds: 300));
    }

    await http.runWithClient(() async {
      await show('workout');
      expect(find.text('Berbasis Workout'), findsOneWidget);
      expect(find.textContaining('program latihan (workout plan)'), findsOneWidget);
      await show('session');
      expect(find.text('Berbasis Sesi'), findsOneWidget);
      expect(find.textContaining('Kuota sesi bersama trainer'), findsOneWidget);
    }, () => client);
  });
}
