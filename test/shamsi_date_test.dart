import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/utils/persian_utils.dart';
import 'package:hesabak/widgets/date_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Shamsi dates convert both ways for every day of 40 years', () {
    for (
      var day = DateTime(2000);
      day.year < 2040;
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final shamsi = JalaliDate.fromDateTime(day);
      expect(shamsi.toDateTime(), day);
      expect(
        shamsi.day,
        lessThanOrEqualTo(JalaliDate.monthLength(shamsi.year, shamsi.month)),
      );
    }
  });

  test('Known dates, leap years and weekdays', () {
    expect(const JalaliDate(1405, 1, 1).toDateTime(), DateTime(2026, 3, 21));
    expect(const JalaliDate(1403, 12, 30).toDateTime(), DateTime(2025, 3, 20));
    expect(JalaliDate.isLeapYear(1403), isTrue);
    expect(JalaliDate.isLeapYear(1404), isFalse);
    expect(JalaliDate.isLeapYear(1408), isTrue);
    expect(const JalaliDate(1405, 10, 3).weekdayNameFa, 'پنجشنبه');
  });

  Future<DateTime? Function()> open(
    WidgetTester tester, {
    required DateTime initial,
    String language = 'fa',
  }) async {
    DateTime? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('fa'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await pickEntryDate(
              context,
              initial: initial,
              persianDigits: true,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => result;
  }

  testWidgets('Picks a day in another month and keeps the time', (
    tester,
  ) async {
    final result = await open(tester, initial: DateTime(2026, 12, 24, 18, 45));
    expect(find.text('پنجشنبه ۳ دی ۱۴۰۵'), findsOneWidget);

    await tester.tap(find.byTooltip('ماه قبل'));
    await tester.pumpAndSettle();
    expect(find.text('آذر ۱۴۰۵'), findsOneWidget);
    await tester.tap(find.text('۱۵'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تایید'));
    await tester.pumpAndSettle();
    expect(result(), DateTime(2026, 12, 6, 18, 45));
  });

  testWidgets('Jumps to a month of another year', (tester) async {
    final result = await open(tester, initial: DateTime(2026, 12, 24));
    await tester.tap(find.text('دی ۱۴۰۵'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('سال قبل'));
    await tester.tap(find.byTooltip('سال قبل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اسفند'));
    await tester.pumpAndSettle();
    expect(find.text('اسفند ۱۴۰۳'), findsOneWidget);
    await tester.tap(find.text('۳۰'));
    await tester.tap(find.text('تایید'));
    await tester.pumpAndSettle();
    expect(result(), DateTime(2025, 3, 20));
  });

  testWidgets('Opens on a date older than the usual range', (tester) async {
    await open(tester, initial: DateTime(2010, 5, 5));
    expect(find.text('چهارشنبه ۱۵ اردیبهشت ۱۳۸۹'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('English keeps the Gregorian calendar', (tester) async {
    await open(tester, initial: DateTime(2026, 12, 24), language: 'en');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(ShamsiDatePickerDialog), findsNothing);
  });
}
