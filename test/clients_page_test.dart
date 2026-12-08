import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/clients_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};
final _now = DateTime(2026, 11, 1);

Map<String, dynamic> _client(int id, String name, {String? status, String? end, int? remaining, String pkg = 'PT 12 Sesi'}) => {
  'id': id,
  'name': name,
  'member_code': 'M00$id',
  'subscription': status == null ? null : {'id': id, 'status': status, 'end_date': end, 'remaining_sessions': remaining, 'package': {'id': 1, 'name': pkg, 'sessions_count': 12}},
};

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  test('package state from status, end date and remaining sessions', () {
    ClientPlan p(Map<String, dynamic> c) => clientPlan(c, now: _now);
    expect(p(_client(1, 'a')).state, PlanState.none);
    expect(p(_client(1, 'a', status: 'active', end: '2026-12-20T00:00:00.000000Z', remaining: 5)).state, PlanState.active);
    expect(p(_client(1, 'a', status: 'active', end: '2026-12-20', remaining: 5)).detail, 's/d 20 Des 2026 • 49 hari lagi');
    expect(p(_client(1, 'a', status: 'active', end: '2026-11-04', remaining: 5)).label, '3 hari lagi');
    expect(p(_client(1, 'a', status: 'active', end: '2026-11-01', remaining: 5)).label, 'Berakhir hari ini');
    expect(p(_client(1, 'a', status: 'active', end: '2026-12-20', remaining: 0)).state, PlanState.sessionsUsedUp);
    // flagged active, but the end date has passed -> expired
    final late = p(_client(1, 'a', status: 'active', end: '2026-10-20', remaining: 3));
    expect(late.state, PlanState.expired);
    expect(late.label, 'Kedaluwarsa');
    expect(late.detail, 'Berakhir 20 Okt 2026 • 12 hari lalu');
    expect(p(_client(1, 'a', status: 'expired', end: null)).state, PlanState.expired);
    expect(p(_client(1, 'a', status: 'cancelled', end: '2026-12-01')).state, PlanState.cancelled);
    expect(p(_client(1, 'a', status: 'pending', end: '2026-12-01')).label, 'Menunggu');
  });

  testWidgets('list shows package, validity and filters by active / expired', (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final future = DateTime.now().add(const Duration(days: 40)).toIso8601String().substring(0, 10);
    final data = [
      _client(1, 'Budi Aktif', status: 'active', end: future, remaining: 7, pkg: 'PT Gold 12'),
      _client(2, 'Citra Lewat', status: 'active', end: '2020-01-31', remaining: 3, pkg: 'PT Silver 8'),
      _client(3, 'Dedi Kosong'),
    ];
    final client = MockClient((req) async => http.Response(jsonEncode({'success': true, 'data': data}), 200, headers: _json));
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: ClientsPage())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('PT Gold 12'), findsOneWidget);
      expect(find.text('Ringkasan klien'), findsOneWidget); // summary hero
      expect(find.text('Total klien'), findsOneWidget);
      expect(find.text('33%'), findsOneWidget); // 1 of 3 clients has a running package
      expect(find.text('Aktif'), findsNWidgets(2)); // hero stat + the client's pill (the chip reads "Aktif (1)")
      expect(find.text('Kedaluwarsa'), findsNWidgets(2));
      expect(find.textContaining('Berakhir 31 Jan 2020'), findsOneWidget);
      expect(find.text('Belum ada paket PT'), findsOneWidget);
      expect(find.text('Semua (3)'), findsOneWidget);

      await tester.tap(find.text('Kedaluwarsa (1)'));
      await tester.pump();
      expect(find.text('Citra Lewat'), findsOneWidget);
      expect(find.text('Budi Aktif'), findsNothing);

      await tester.tap(find.text('Aktif (1)'));
      await tester.pump();
      expect(find.text('Budi Aktif'), findsOneWidget);
      expect(find.text('Citra Lewat'), findsNothing);
      expect(find.text('7'), findsOneWidget); // sessions left
    }, () => client);
  });
}
