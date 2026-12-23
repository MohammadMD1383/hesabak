import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabak/models/contact.dart';
import 'package:hesabak/models/transaction.dart';
import 'package:hesabak/services/database_helper.dart';
import 'package:hesabak/utils/persian_utils.dart';
import 'package:hesabak/utils/statement_formatter.dart';

void main() {
  group('PersianUtils Tests', () {
    test('numberToWords converts Persian words correctly', () {
      expect(PersianUtils.numberToWords(0), 'صفر');
      expect(PersianUtils.numberToWords(123), 'صد و بیست و سه');
      expect(PersianUtils.numberToWords(1000), 'یک هزار');
      expect(PersianUtils.numberToWords(1001), 'یک هزار و یک');
      expect(PersianUtils.numberToWords(1100), 'یک هزار و صد');
      expect(
        PersianUtils.numberToWords(1234567),
        'یک میلیون و دویست و سی و چهار هزار و پانصد و شصت و هفت',
      );
    });

    test('numberToWordsEn converts English words correctly', () {
      expect(PersianUtils.numberToWordsEn(0), 'Zero');
      expect(PersianUtils.numberToWordsEn(150000), 'One hundred fifty thousand');
      expect(PersianUtils.numberToWordsEn(42), 'Forty-two');
    });

    test('formatWithCommas formats correctly including Persian digits', () {
      expect(PersianUtils.formatWithCommas('123'), '123');
      expect(PersianUtils.formatWithCommas('1234'), '1,234');
      expect(PersianUtils.formatWithCommas('1234567'), '1,234,567');
      expect(PersianUtils.formatWithCommas('۱۲۳۴۵'), '12,345');
      expect(PersianUtils.formatWithCommas(''), '');
    });

    test('digit conversions work bidirectionally', () {
      expect(PersianUtils.toPersianDigits('10,500'), '۱۰,۵۰۰');
      expect(PersianUtils.toEnglishDigits('۱۲۳۴۵'), '12345');
    });

    test('JalaliDate converts known Gregorian dates accurately', () {
      final nowruz1403 = JalaliDate.fromDateTime(DateTime(2024, 3, 20));
      expect(nowruz1403.year, 1403);
      expect(nowruz1403.month, 1);
      expect(nowruz1403.day, 1);

      final nowruz1404 = JalaliDate.fromDateTime(DateTime(2025, 3, 21));
      expect(nowruz1404.year, 1404);
      expect(nowruz1404.month, 1);
      expect(nowruz1404.day, 1);

      final dec2026 = JalaliDate.fromDateTime(DateTime(2026, 12, 23));
      expect(dec2026.year, 1405);
      expect(dec2026.month, 10);
      expect(dec2026.day, 2);
      expect(dec2026.monthNameFa, 'دی');
    });

    test('StatementFormatter builds readable Persian statement', () {
      final contact = Contact(
        id: 'c1',
        name: 'علی',
        transactions: [
          FinancialTransaction(
            id: 't1',
            amount: 500000,
            currency: Currency.rial,
            type: TransactionType.credit,
            description: 'ناهار',
            dateTime: DateTime(2026, 12, 23, 13, 30),
          ),
        ],
      );
      final text = StatementFormatter.formatContactStatement(
        contact: contact,
        currency: Currency.toman,
        isFa: true,
      );
      expect(text, contains('علی'));
      expect(text, contains('50,000'));
      expect(text, contains('ناهار'));
    });

    test('DatabaseHelper validates SQLite header bytes', () {
      expect(DatabaseHelper.isValidSqliteBytes(Uint8List(10)), isFalse);
      final valid = Uint8List(128);
      final magic = 'SQLite format 3\x00'.codeUnits;
      for (int i = 0; i < magic.length; i++) {
        valid[i] = magic[i];
      }
      expect(DatabaseHelper.isValidSqliteBytes(valid), isTrue);
    });
  });
}
