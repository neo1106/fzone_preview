import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/trainer/home_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:fzone_preview/ui/modern.dart';
import 'package:fzone_preview/ui/responsive.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> _session(int i) => {
  'id': i,
  'status': 'scheduled',
  'client_name': 'Klien dengan nama yang cukup panjang nomor $i',
  'start_time': '09:00',
  'scheduled_date': '2026-10-31T00:00:00.000000Z',
  'package_name': 'Paket Private Training 12 Sesi',
};

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  for (final size in const [Size(320, 640), Size(390, 800), Size(768, 1024), Size(1280, 800), Size(1920, 1080)]) {
    testWidgets('trainer tiles lay out in the grid at ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppNav.register(items: const [NavItem('Beranda', Icons.home_outlined, Icons.home_rounded)], current: () => 0, go: (_) {}, responsive: true);
      addTearDown(AppNav.unregister);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidthFor(size.width)),
                child: ResponsiveGrid(gap: 8, children: [
                  for (var i = 1; i <= 5; i++) SessionTile(_session(i), showDate: false),
                  for (var i = 1; i <= 3; i++) ActivityTile(_session(i)),
                ]),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('trainer pushed pages get the side navigation with the Scan action', (tester) async {
    var scanned = false;
    AppNav.register(
      items: [
        const NavItem('Beranda', Icons.home_outlined, Icons.home_rounded),
        NavItem('Scan', Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded, onAction: () => scanned = true),
      ],
      current: () => 0,
      go: (_) {},
      responsive: true,
    );
    addTearDown(AppNav.unregister);
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const SubPage(title: 'Uji', body: Text('isi'))));
    await tester.pumpAndSettle();
    expect(find.byType(SideNav), findsOneWidget);
    await tester.tap(find.text('Scan'));
    expect(scanned, isTrue);
  });
}

double contentMaxWidthFor(double w) => w >= Breakpoints.desktop ? 1120 : 640;
