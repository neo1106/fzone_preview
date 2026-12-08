import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/home_page.dart';
import 'package:fzone_preview/member/package_cards.dart';
import 'package:fzone_preview/member/pay_sheet.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:fzone_preview/ui/modern.dart';
import 'package:fzone_preview/ui/responsive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _p(int i, ProductKind k) => Product(
  kind: k,
  id: i,
  name: i.isEven ? 'Gold Membership $i' : 'Paket Reguler $i',
  price: 350000 * i,
  note: '30 hari',
  description: 'Akses gym penuh, loker, dan handuk.',
  raw: const {'features': ['Akses gym', 'Loker', 'Handuk']},
);

Widget _app(Widget child) => MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)));

void main() {
  for (final size in const [Size(320, 640), Size(390, 800), Size(768, 1024), Size(1280, 800), Size(1920, 1080)]) {
    testWidgets('package grids lay out without errors at ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ResponsiveGrid(children: [
            for (var i = 1; i <= 5; i++) MembershipPackageCard(product: _p(i, ProductKind.membership), onBought: () {}),
            for (var i = 1; i <= 3; i++) ClassPackageCard(product: _p(i, ProductKind.classPackage), onBought: () {}),
          ]),
        ),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('SideNav shows every item and reports taps', (tester) async {
    var tapped = -1;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Row(children: [
          SideNav(
            index: 1,
            onSelect: (i) => tapped = i,
            items: const [NavItem('Beranda', Icons.home_outlined, Icons.home_rounded), NavItem('Kelas', Icons.event_outlined, Icons.event_rounded)],
          ),
        ]),
      ),
    ));
    expect(find.text('Beranda'), findsOneWidget);
    await tester.tap(find.text('Beranda'));
    expect(tapped, 0);
  });

  for (final size in const [Size(320, 640), Size(390, 800), Size(768, 1024), Size(1100, 800), Size(1440, 900)]) {
    testWidgets('member home renders at ${size.width.toInt()}px', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppNav.register(items: const [NavItem('Beranda', Icons.home_outlined, Icons.home_rounded)], current: () => 0, go: (_) {}, responsive: true);
      addTearDown(AppNav.unregister);
      final client = MockClient((req) async => http.Response('{"success":true,"data":{}}', 200, headers: {'content-type': 'application/json'}));
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(
            body: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: size.width >= 700 ? 1120 : 640), child: MemberHomePage(onNavigate: (_) {}))),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Kelas mendatang'), findsOneWidget);
      }, () => client);
    });
  }

  testWidgets('pushed pages get the side navigation on desktop and the bottom bar on phones', (tester) async {
    AppNav.register(items: const [NavItem('Beranda', Icons.home_outlined, Icons.home_rounded), NavItem('Kelas', Icons.event_outlined, Icons.event_rounded)], current: () => 0, go: (_) {}, responsive: true);
    addTearDown(AppNav.unregister);
    addTearDown(tester.view.reset);
    Future<void> show(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const SubPage(title: 'Uji', body: Text('isi'))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show(const Size(1280, 800));
    expect(find.byType(SideNav), findsOneWidget);
    expect(find.byType(FloatingNav), findsNothing);

    await show(const Size(768, 1024)); // tablet
    expect(find.byType(SideNav), findsOneWidget);

    await show(const Size(390, 800));
    expect(find.byType(SideNav), findsNothing);
    expect(find.byType(FloatingNav), findsOneWidget);
  });
}
