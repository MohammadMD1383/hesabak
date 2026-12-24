import 'package:flutter/services.dart';
import 'persian_utils.dart';

class CurrencyTextInputFormatter extends TextInputFormatter {
  const CurrencyTextInputFormatter({this.persianDigits = false});

  static const int maxDigits = 15;

  /// Shows what is typed in Persian digits, like the rest of the app.
  final bool persianDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Normalize Persian/Arabic digits to ASCII and strip non-digits
    String digitsOnly = PersianUtils.toEnglishDigits(newValue.text)
        .replaceAll(RegExp(r'[^\d]'), '');

    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Strip leading zeros except when the only digit is '0'
    digitsOnly = digitsOnly.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    if (digitsOnly.length > maxDigits) {
      digitsOnly = digitsOnly.substring(0, maxDigits);
    }

    final String grouped = PersianUtils.formatWithCommas(digitsOnly);
    final String formatted = persianDigits
        ? PersianUtils.toPersianDigits(grouped)
        : grouped;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
