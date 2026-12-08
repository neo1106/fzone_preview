import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/auth/auth_gate.dart';
import 'package:fzone_preview/auth/login_page.dart';
import 'package:fzone_preview/ui/kit.dart';

void main() {
  for (final size in const [Size(320, 560), Size(390, 800), Size(800, 500), Size(1280, 800)]) {
    testWidgets('onboarding then login at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AuthGate()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Check-in tanpa antre'), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('LANJUT'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 600));
      }
      expect(find.text('Membership di genggaman'), findsOneWidget);
      expect(find.text('MULAI'), findsOneWidget);
      await tester.tap(find.text('MULAI'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(LoginPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Lewati goes straight to login', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const AuthGate()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Lewati'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LoginPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
