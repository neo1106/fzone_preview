import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/core/connection_check.dart';
import 'package:fzone_preview/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('splash reports no internet / server down and retries', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final answers = [ConnectionResult.noInternet, ConnectionResult.serverDown, ConnectionResult.ok];
    var calls = 0;
    await tester.pumpWidget(BootApp(check: ({onStage}) async {
      onStage?.call('internet');
      onStage?.call('server');
      return answers[calls++];
    }));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Menghubungkan ke server…'), findsOneWidget); // progress while checking

    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tidak dapat terhubung ke server'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tidak dapat terhubung ke server'), findsNothing);
    expect(find.text('Tidak ada koneksi internet'), findsNothing);
    expect(calls, 3);
    await tester.pumpWidget(const SizedBox());
  });
}
