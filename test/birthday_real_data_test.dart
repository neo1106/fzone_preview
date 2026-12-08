import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/birthdays_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Renders the page with a real backend response (set BIRTHDAYS_JSON to a saved /trainer/birthdays reply).
void main() {
  final path = Platform.environment['BIRTHDAYS_JSON'];
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('real response: every member whose birthday is today gets a wish button', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final body = File(path!).readAsStringSync();
    final client = MockClient((req) async => http.Response(body, 200, headers: {'content-type': 'application/json'}));

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const BirthdaysPage()));
      await tester.pumpAndSettle();
      final buttons = find.text('Ucapkan');
      // ignore: avoid_print
      print('tombol "Ucapkan" terlihat: ${tester.widgetList(buttons).length} | "Terkirim": ${tester.widgetList(find.text("Terkirim")).length} | "Hari ini" (judul): ${tester.widgetList(find.text("Hari ini")).length}');
      expect(buttons, findsNWidgets(3));
    }, () => client);
  }, skip: path == null);
}
