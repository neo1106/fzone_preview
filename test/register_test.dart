import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/auth/login_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('login links to register and the form validates', (tester) async {
    tester.view.physicalSize = const Size(412 * 2.625, 915 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const LoginPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Belum punya akun?'), findsOneWidget);

    await tester.tap(find.text('Daftar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Buat akun member baru'), findsOneWidget);

    // Submitting an empty form shows the field errors instead of calling the server.
    await tester.scrollUntilVisible(find.widgetWithText(FilledButton, 'DAFTAR'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.widgetWithText(FilledButton, 'DAFTAR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Nama wajib diisi'), findsOneWidget);
  });
}
