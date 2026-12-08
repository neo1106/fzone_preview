import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/attendance_history_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('attendance history renders summary and visits', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final client = MockClient((req) async => http.Response(
      '{"success":true,"data":{"current_page":1,"last_page":1,"total":2,"data":['
      '{"id":2,"date":"2025-12-17T17:00:00.000000Z","check_in_time":"20:31:25","check_out_time":"22:01:00","notes":"Check-in via POS Terminal","gym_branch":{"name":"Flexzone Gym"}},'
      '{"id":1,"date":"2025-11-02T17:00:00.000000Z","check_in_time":"09:00:00","check_out_time":null,"gym_branch":{"name":"Flexzone Gym"}}]}}',
      200, headers: {'content-type': 'application/json'}));
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AttendanceHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Total kunjungan'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('20:31'), findsOneWidget);
      expect(find.text('1j 30m'), findsWidgets);
      expect(tester.takeException(), isNull);
    }, () => client);
  });
}
