import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/ui/backdrop.dart';
import 'package:fzone_preview/ui/kit.dart';

Widget _app({bool dark = false, bool reduceMotion = false}) => MaterialApp(
  theme: buildTheme(dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion), child: child!),
  home: const Scaffold(body: AppBackdrop(child: Center(child: Text('isi halaman')))),
);

void main() {
  tearDown(() => AppBackdrop.animate = false); // the suite default (see flutter_test_config.dart)

  testWidgets('paints behind the content and keeps the content on top', (tester) async {
    await tester.pumpWidget(_app());
    expect(find.text('isi halaman'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBackdrop), matching: find.byType(CustomPaint)), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animates when enabled: frames keep being scheduled', (tester) async {
    AppBackdrop.animate = true;
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isTrue); // the loop is running
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox()); // disposes the ticker
  });

  testWidgets('stays still when switched off, so pumpAndSettle can settle', (tester) async {
    AppBackdrop.animate = false;
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle(); // would time out if something kept animating
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('respects the system "reduce motion" setting', (tester) async {
    AppBackdrop.animate = true;
    await tester.pumpWidget(_app(reduceMotion: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(find.text('isi halaman'), findsOneWidget);
  });

  testWidgets('works in the dark theme too', (tester) async {
    AppBackdrop.animate = true;
    await tester.pumpWidget(_app(dark: true));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('isi halaman'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the glows actually move: the painted background differs between two moments', (tester) async {
    AppBackdrop.animate = true;
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: RepaintBoundary(key: key, child: const AppBackdrop(child: SizedBox.expand()))),
    ));

    Future<List<int>> snapshot() async {
      final bytes = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: .5);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return data!.buffer.asUint8List().toList();
      });
      return bytes!;
    }

    await tester.pump(const Duration(milliseconds: 100));
    final early = await snapshot();
    await tester.pump(const Duration(seconds: 20));
    final later = await snapshot();
    var differing = 0;
    for (var i = 0; i < early.length; i++) {
      if ((early[i] - later[i]).abs() > 1) differing++;
    }
    expect(differing, greaterThan(early.length ~/ 50), reason: 'at least ~2% of the channel values change within 20 s');
    await tester.pumpWidget(const SizedBox());
  });
}
