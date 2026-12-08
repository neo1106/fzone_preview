import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fzone_preview/member/birthday_alert.dart';
import 'package:fzone_preview/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The API sends WIB midnight of 14 Sep 1995 as 13 Sep 17:00 UTC.
  const dob = '1995-09-13T17:00:00.000000Z';

  test('birthday is matched on the local calendar date', () {
    expect(isBirthdayToday(dob, DateTime(2026, 9, 14, 9)), isTrue);
    expect(isBirthdayToday(dob, DateTime(2026, 9, 13, 23)), isFalse);
    expect(isBirthdayToday(dob, DateTime(2026, 9, 15)), isFalse);
    expect(isBirthdayToday(null, DateTime(2026, 9, 14)), isFalse);
    expect(birthdayAge(dob, DateTime(2026, 9, 14)), 31);
  });

  test('29 February is celebrated on 28 February in non-leap years', () {
    const leap = '2000-02-28T17:00:00.000000Z'; // 29 Feb 2000 WIB
    expect(isBirthdayToday(leap, DateTime(2026, 2, 28)), isTrue);
    expect(isBirthdayToday(leap, DateTime(2028, 2, 28)), isFalse);
    expect(isBirthdayToday(leap, DateTime(2028, 2, 29)), isTrue);
  });

  testWidgets('alert shows on the birthday, can be closed, and stays closed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Widget app(DateTime now) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: MemberBirthdayAlert(name: 'Septian Yoga Hapsara', dob: dob, now: now)),
    );

    await tester.pumpWidget(app(DateTime(2026, 9, 15)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selamat ulang tahun'), findsNothing);

    await tester.pumpWidget(app(DateTime(2026, 9, 14)));
    await tester.pumpAndSettle();
    expect(find.text('Selamat ulang tahun, Septian! 🎉'), findsOneWidget);
    expect(find.textContaining('genap 31 tahun'), findsOneWidget);

    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selamat ulang tahun'), findsNothing);

    // Rebuilt later the same day: still closed.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(DateTime(2026, 9, 14)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selamat ulang tahun'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
