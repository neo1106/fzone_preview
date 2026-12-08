import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/private_training_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('private training page renders hero, upcoming and history', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final future = DateTime.now().add(const Duration(days: 3));
    final fd = '${future.year}-${future.month.toString().padLeft(2, '0')}-${future.day.toString().padLeft(2, '0')}';
    final client = MockClient((req) async {
      final p = req.url.path;
      String body;
      if (p.endsWith('/dashboard')) {
        body = '{"success":true,"data":{"has_subscription":true,"active_subscription":{"id":1,"package":{"name":"PT 12 Sesi"},"trainer":{"name":"Faiz Krisnadi"},"end_date":"2026-12-31","sessions_total":12,"sessions_completed":5,"sessions_remaining":7}}}';
      } else if (p.endsWith('/subscriptions')) {
        body = '{"success":true,"data":[{"id":1,"status":"active","package":{"name":"PT 12 Sesi"},"trainer":{"name":"Faiz Krisnadi"},"end_date":"2026-12-31","sessions_total":12,"sessions_remaining":7}]}';
      } else {
        body = '{"success":true,"data":[{"id":9,"scheduled_at":"$fd 18:00","status":"scheduled","can_cancel":true,"trainer":{"name":"Faiz Krisnadi"},"session_type":{"name":"Strength"}},'
            '{"id":8,"scheduled_at":"2026-10-01 18:00","status":"completed","rating":5,"trainer":{"name":"Faiz Krisnadi"},"session_type":null}]}';
      }
      return http.Response(body, 200, headers: {'content-type': 'application/json'});
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const PrivateTrainingPage()));
      await tester.pumpAndSettle();
      expect(find.text('PT 12 Sesi'), findsOneWidget);
      expect(find.text('Sesi mendatang'), findsOneWidget);
      expect(find.text('Strength'), findsOneWidget);
      expect(find.text('Riwayat sesi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => client);
  });
}
