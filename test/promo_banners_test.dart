import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/promo_banners.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Widget _app() => MaterialApp(theme: buildTheme(Brightness.light), home: const Scaffold(body: SingleChildScrollView(child: PromoBanners())));

void main() {
  testWidgets('shows banners from the API and advances by itself', (tester) async {
    final client = MockClient((req) async => !req.url.path.endsWith('/member/profile/banners') ? http.Response('not found', 404) : http.Response(
      '{"success":true,"data":['
      '{"id":1,"title":"CROSSFIT TRAINING","subtitle":"Latihan bersama pelatih","image":null,"call_to_action_text":"Daftar","call_to_action_url":"https://example.com"},'
      '{"id":2,"title":"Promo Akhir Tahun","subtitle":"Diskon membership","image":null,"call_to_action_text":null,"call_to_action_url":null}]}',
      200, headers: {'content-type': 'application/json'}));
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('CROSSFIT TRAINING'), findsOneWidget);
      expect(find.text('Daftar'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Promo Akhir Tahun'), findsOneWidget);

      await tester.pumpWidget(const SizedBox()); // disposes the autoplay timer
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets('renders nothing when there are no banners or the request fails', (tester) async {
    final empty = MockClient((req) async => http.Response('{"success":true,"data":[]}', 200, headers: {'content-type': 'application/json'}));
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.byType(AspectRatio), findsNothing);
    }, () => empty);

    final broken = MockClient((req) async => http.Response('boom', 500));
    await http.runWithClient(() async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.byType(AspectRatio), findsNothing);
    }, () => broken);
  });
}
