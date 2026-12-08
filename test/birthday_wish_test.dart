import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/birthdays_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> member(int id, String name, {bool today = true, bool wished = false, bool mine = false}) => {
  'id': id, 'member_code': 'FZ00$id', 'name': name, 'photo': null, 'phone': mine ? '0812' : null,
  'date_of_birth': '1990-10-28', 'birthday': today ? '2026-10-28' : '2026-10-30', 'age': 36,
  'days_until': today ? 0 : 2, 'is_today': today, 'is_my_client': mine, 'wished': wished,
};

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('trainer can open the wish sheet and send a wish', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final requests = <String>[];
    final client = MockClient((req) async {
      requests.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''} ${req.body}');
      if (req.method == 'GET') {
        return http.Response(jsonEncode({
          'success': true,
          'data': {'days': 7, 'total': 3, 'today_count': 2, 'birthdays': [member(50, 'Adhika Kamaludin'), member(51, 'Sudah Dikirim', wished: true), member(52, 'Besok Ulang Tahun', today: false)]},
        }), 200, headers: {'content-type': 'application/json'});
      }
      return http.Response(jsonEncode({'success': true, 'message': 'Ucapan terkirim.', 'data': {'notification_id': 1}}), 201, headers: {'content-type': 'application/json'});
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const BirthdaysPage()));
      await tester.pumpAndSettle();

      expect(find.text('Adhika Kamaludin'), findsOneWidget, reason: 'daftar tampil');
      expect(find.text('Ucapkan'), findsOneWidget, reason: 'tombol hanya untuk yang berulang tahun hari ini dan belum diucapkan');
      expect(find.text('Terkirim'), findsOneWidget);

      await tester.tap(find.text('Ucapkan'));
      await tester.pumpAndSettle();
      expect(find.text('Kirim ucapan ulang tahun'), findsOneWidget, reason: 'lembar ucapan terbuka');

      await tester.tap(find.text('Kirim ucapan'));
      await tester.pumpAndSettle();
    }, () => client);

    expect(requests.any((r) => r.startsWith('POST /api/mobile/v1/trainer/birthdays/50/wish')), isTrue, reason: 'permintaan kirim ucapan terkirim');
  });
}
