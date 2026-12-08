import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/ui/kit.dart';

void main() {
  setUp(() => AsyncBody.autoRefresh = true);
  tearDown(() => AsyncBody.autoRefresh = false); // suite default

  Widget app(Future<int> Function() load, {Widget? over}) => MaterialApp(
    theme: buildTheme(Brightness.light),
    home: Scaffold(body: AsyncBody<int>(load: load, interval: const Duration(seconds: 10), builder: (c, d, r) => ListView(children: [Text('nilai $d')]))),
  );

  testWidgets('refreshes silently on its own: new data appears without a spinner', (tester) async {
    var n = 0;
    await tester.pumpWidget(app(() async => ++n));
    await tester.pump();
    expect(find.text('nilai 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(find.text('nilai 2'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing); // never flashes a spinner
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(find.text('nilai 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // cancels the timer
  });

  testWidgets('a failing silent refresh keeps the content on screen', (tester) async {
    var n = 0;
    await tester.pumpWidget(app(() async {
      if (++n > 1) throw Exception('offline');
      return 7;
    }));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(find.text('nilai 7'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('refreshes when the app returns to the foreground, but not while in the background', (tester) async {
    var n = 0;
    await tester.pumpWidget(app(() async => ++n));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 30)); // timer ticks are ignored while paused
    await tester.pump();
    expect(n, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('nilai 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('does not poll while hidden behind another route', (tester) async {
    var n = 0;
    await tester.pumpWidget(app(() async => ++n));
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('halaman lain'))));
    await tester.pumpAndSettle();
    final before = n;
    await tester.pump(const Duration(seconds: 40));
    expect(n, before);
    nav.pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(n, greaterThan(before)); // polling resumes when visible again
    await tester.pumpWidget(const SizedBox());
  });
}
