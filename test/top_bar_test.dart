import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:fzone_preview/ui/modern.dart';

Widget _bar({required bool home, VoidCallback? onBack}) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Scaffold(body: Column(children: [TopBar(title: 'Jadwal', home: home, onBack: onBack, onBell: () {})])),
);

void main() {
  testWidgets('tabs other than Home show a back arrow that returns to Home', (tester) async {
    var back = 0;
    await tester.pumpWidget(_bar(home: false, onBack: () => back++));
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    expect(back, 1);
  });

  testWidgets('Home has no back arrow', (tester) async {
    await tester.pumpWidget(_bar(home: true, onBack: () {}));
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
  });

  testWidgets('no onBack, no arrow (previous behaviour)', (tester) async {
    await tester.pumpWidget(_bar(home: false));
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
  });
}
