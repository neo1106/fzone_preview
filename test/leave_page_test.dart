import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/leave_page.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

const _json = {'content-type': 'application/json'};

String _iso(int daysFromToday) {
  final d = DateTime.now().add(Duration(days: daysFromToday));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _info({int advance = 0, int free = 7, int used = 2, bool paid = true}) => {
  'min_days': 1,
  'max_days': 30,
  'min_advance_days': advance,
  'is_paid': paid,
  'pricing_type': 'flat',
  'daily_fee': 0,
  'flat_fee': 100000,
  'free_days_per_year': free,
  'used_free_days': used,
  'remaining_free_days': free - used,
};

Map<String, dynamic> _leave(int id, String status, int from, int to, {String reason = '', String rejection = '', double fee = 0, String payment = 'waived'}) => {
  'id': id,
  'status': status,
  'start_date': _iso(from),
  'end_date': _iso(to),
  'total_days': to - from + 1,
  'fee_amount': fee,
  'payment_status': payment,
  'reason': reason,
  'rejection_reason': rejection,
  'subscription': {'membership': {'name': 'Gold 12 Bulan'}},
};

class _Calls {
  Map<String, dynamic>? posted;
  String? cancelled;
  Map<String, dynamic>? feeBody;
}

MockClient _api(_Calls calls, {bool membership = true, Map<String, dynamic>? info, List<Map<String, dynamic>>? leaves, int subEndDays = 300, Map<String, dynamic>? storeError}) => MockClient((req) async {
  final p = req.url.path;
  Map<String, dynamic> ok(dynamic data) => {'success': true, 'data': data};
  http.Response r(Object body, [int code = 200]) => http.Response(jsonEncode(body), code, headers: _json);
  final i = info ?? _info();

  if (req.method == 'POST' && p.endsWith('/member/leaves/calculate-fee')) {
    calls.feeBody = jsonDecode(req.body) as Map<String, dynamic>;
    return r(ok({'fee': 100000, 'free_days_per_year': 7, 'used_free_days': 2, 'remaining_free_days': 5, 'free_days_used': 5, 'chargeable_days': 2}));
  }
  if (req.method == 'POST' && p.endsWith('/cancel')) {
    calls.cancelled = p;
    return r({'success': true, 'message': 'ok'});
  }
  if (req.method == 'POST' && p.endsWith('/member/leaves')) {
    if (storeError != null) return r(storeError, 422);
    calls.posted = jsonDecode(req.body) as Map<String, dynamic>;
    return r({'success': true, 'message': 'Pengajuan cuti berhasil dikirim. Menunggu persetujuan.', 'data': {'id': 99}}, 201);
  }
  if (p.endsWith('/member/leaves/subscription')) {
    if (!membership) return r({'success': false, 'message': 'Anda tidak memiliki membership aktif.'}, 404);
    return r(ok({'subscription': {'id': 1, 'membership_name': 'Gold 12 Bulan', 'start_date': _iso(-100), 'end_date': _iso(subEndDays)}, 'leave_info': i}));
  }
  if (p.endsWith('/member/leaves/summary')) return r(ok({'pending': 1, 'approved': 1, 'completed': 3}));
  if (p.endsWith('/member/leaves/settings')) return r(ok({...i, 'notes': 'Bawa kartu member saat kembali.'}));
  if (p.endsWith('/member/leaves')) return r(ok({'data': leaves ?? []}));
  return r({'success': true, 'data': []});
});

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _show(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 200));
}

Future<void> _open(WidgetTester t, MockClient client, {Size size = const Size(400, 1000)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: const LeavePage()));
  await _settle(t);
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('shows the allowance, the rules and the history with each request\'s status', (tester) async {
    final calls = _Calls();
    final client = _api(calls, info: _info(advance: 3), leaves: [
      _leave(5, 'pending', 20, 25, reason: 'Liburan keluarga', fee: 100000, payment: 'pending'),
      _leave(4, 'rejected', -40, -35, rejection: 'Bentrok dengan renovasi gym'),
      _leave(3, 'approved', -2, 3),
      _leave(2, 'completed', -90, -84),
      _leave(1, 'cancelled', -120, -118),
    ]);
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('Membership aktif'), findsOneWidget);
      expect(find.text('Gold 12 Bulan'), findsWidgets);
      expect(find.text('Jatah cuti gratis 7 hari / tahun'), findsOneWidget);
      expect(find.text('5'), findsWidgets); // free days left in the ring
      expect(find.text('Ajukan cuti'), findsOneWidget);

      await _show(tester, find.text('Ketentuan cuti'));
      expect(find.text('1–30 hari per pengajuan.'), findsOneWidget);
      expect(find.textContaining('per pengajuan. Gratis 7 hari pertama tiap tahun.'), findsOneWidget);
      expect(find.text('Ajukan minimal 3 hari sebelum cuti dimulai.'), findsOneWidget);
      expect(find.text('Bawa kartu member saat kembali.'), findsOneWidget);

      await _show(tester, find.text('Riwayat pengajuan (5)'));
      expect(find.text('Menunggu persetujuan'), findsOneWidget);
      expect(find.text('Sedang cuti'), findsOneWidget); // approved and today is inside the range
      await _show(tester, find.text('Alasan penolakan: Bentrok dengan renovasi gym'));
      expect(find.text('Ditolak'), findsOneWidget);
      expect(find.text('Selesai'), findsWidgets);
      expect(find.text('Dibatalkan'), findsOneWidget);
    }, () => client);
  });

  testWidgets('without an active membership there is nothing to request', (tester) async {
    final client = _api(_Calls(), membership: false);
    await http.runWithClient(() async {
      await _open(tester, client);
      expect(find.text('Belum ada membership aktif'), findsOneWidget);
      expect(find.text('Ajukan cuti'), findsNothing);
      expect(find.text('Belum ada pengajuan cuti.'), findsOneWidget);
    }, () => client);
  });

  testWidgets('request flow: quick duration, live cost, reason, and the exact request sent', (tester) async {
    final calls = _Calls();
    final client = _api(calls, info: _info(advance: 3));
    await http.runWithClient(() async {
      await _open(tester, client);
      await tester.tap(find.text('Ajukan cuti'));
      await _settle(tester);
      expect(find.text('Pilih tanggal cuti'), findsOneWidget); // submit disabled until dates are chosen
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Pilih tanggal cuti')).onPressed, isNull);

      await tester.tap(find.widgetWithText(ChoiceChip, '7 hari'));
      await _settle(tester);
      expect(calls.feeBody, {'total_days': 7});
      expect(find.text('7 hari'), findsWidgets);
      expect(find.text('Memakai jatah gratis'), findsOneWidget);
      expect(find.text('5 hari'), findsOneWidget);
      expect(find.text('Dikenakan biaya'), findsOneWidget);
      expect(find.text('2 hari'), findsOneWidget);
      expect(find.textContaining('100.000'), findsWidgets);
      expect(find.textContaining('diperpanjang 7 hari'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Liburan'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Kirim pengajuan • 7 hari'));
      await _settle(tester);

      expect(calls.posted?['start_date'], _iso(3)); // earliest start = today + 3 days notice
      expect(calls.posted?['end_date'], _iso(9)); // 7 days inclusive
      expect(calls.posted?['reason'], 'Liburan');
      expect(find.text('Ajukan cuti', skipOffstage: false), findsOneWidget); // back on the page, sheet closed
      expect(find.text('Kirim pengajuan • 7 hari'), findsNothing);
    }, () => client);
  });

  testWidgets('a rule violation from the server is explained in the form', (tester) async {
    final calls = _Calls();
    final client = _api(calls, storeError: {'success': false, 'message': 'Validasi gagal', 'errors': {'duration': 'Durasi cuti maksimal 30 hari.'}});
    await http.runWithClient(() async {
      await _open(tester, client);
      await tester.tap(find.text('Ajukan cuti'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, '3 hari'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Kirim pengajuan • 3 hari'));
      await _settle(tester);
      expect(find.text('Durasi cuti maksimal 30 hari.'), findsOneWidget);
      expect(find.text('Kirim pengajuan • 3 hari'), findsOneWidget); // still open to fix it
    }, () => client);
  });

  testWidgets('a membership about to end cannot take a leave', (tester) async {
    final client = _api(_Calls(), info: _info(advance: 5), subEndDays: 2);
    await http.runWithClient(() async {
      await _open(tester, client);
      await tester.tap(find.text('Ajukan cuti'));
      await _settle(tester);
      expect(find.textContaining('terlalu singkat'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '7 hari'), findsNothing); // no quick durations either
    }, () => client);
  });

  testWidgets('a pending request can be cancelled after confirming', (tester) async {
    final calls = _Calls();
    final client = _api(calls, leaves: [_leave(5, 'pending', 20, 25)]);
    await http.runWithClient(() async {
      await _open(tester, client);
      await _show(tester, find.text('Batalkan pengajuan'));
      await tester.tap(find.text('Batalkan pengajuan'));
      await _settle(tester);
      expect(find.text('Batalkan pengajuan?'), findsOneWidget);
      expect(calls.cancelled, isNull); // nothing is sent before confirming
      await tester.tap(find.widgetWithText(FilledButton, 'Batalkan'));
      await _settle(tester);
      expect(calls.cancelled, '/api/mobile/v1/member/leaves/5/cancel');
    }, () => client);
  });
}
