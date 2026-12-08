import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/subscriptions_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

String _sub(int id, String name, String status, String end, int total, int used, {String sessions = '[]'}) =>
    '{"id":$id,"status":"$status","start_date":"2026-09-01T00:00:00.000000Z","end_date":"$end",'
    '"member":{"id":$id,"name":"$name","photo":"members/member_$id.jpg"},"package":{"id":1,"name":"PT 10 SESSION"},'
    '"total_sessions":$total,"used_sessions":$used,"remaining_sessions":${total - used},"scheduled_sessions":0,"sessions":$sessions}';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('trainer subscriptions: summary, filters and recent sessions', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final soon = DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String();
    final far = DateTime.now().add(const Duration(days: 60)).toUtc().toIso8601String();
    final past = DateTime.now().subtract(const Duration(days: 20)).toUtc().toIso8601String();
    final sessions = '[{"id":1,"status":"completed","scheduled_date":"2026-09-10T00:00:00.000000Z","scheduled_start_time":"10:00","scheduled_end_time":"11:00"}]';
    final client = MockClient((req) async => http.Response(
      '{"success":true,"data":[${_sub(1, 'Budi Santoso', 'active', far, 10, 4, sessions: sessions)},'
      '${_sub(2, 'Citra Dewi', 'active', soon, 10, 8)},'
      '${_sub(3, 'Dedi Kurnia', 'active', past, 10, 3)},'
      '${_sub(4, 'Eka Putri', 'cancelled', far, 10, 0)}]}',
      200, headers: {'content-type': 'application/json'}));

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const TrainerSubscriptionsPage()));
      await tester.pumpAndSettle();

      // Two are live (one ends in 5 days); the lapsed and cancelled ones are not.
      expect(find.text('paket aktif'), findsOneWidget);
      expect(find.text('Aktif (2)'), findsOneWidget);
      expect(find.text('Segera berakhir (1)'), findsOneWidget);
      expect(find.text('Selesai (2)'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Dedi Kurnia'), findsNothing);
      expect(find.text('5 hari lagi'), findsOneWidget);

      await tester.ensureVisible(find.text('Selesai (2)'));
      await tester.tap(find.text('Selesai (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Dedi Kurnia'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsNothing);

      await tester.ensureVisible(find.text('Semua (4)'));
      await tester.tap(find.text('Semua (4)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'citra');
      await tester.pumpAndSettle();
      expect(find.text('Citra Dewi'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsNothing);

      await tester.enterText(find.byType(TextField), 'budi');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sesi terakhir (1)'));
      await tester.pumpAndSettle();
      expect(find.text('10:00 – 11:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => client);
  });
}
