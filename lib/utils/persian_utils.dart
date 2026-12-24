class JalaliDate {
  final int year;
  final int month;
  final int day;

  const JalaliDate(this.year, this.month, this.day);

  static const List<String> monthNamesFa = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static const List<String> monthNamesEnShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  factory JalaliDate.fromDateTime(DateTime date) {
    final int gy = date.year;
    final int gm = date.month;
    final int gd = date.day;
    const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final int gy2 = (gm > 2) ? (gy + 1) : gy;
    int days = 355666 +
        (365 * gy) +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd +
        gdm[gm - 1];

    int jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;

    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }

    final int jm;
    final int jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    return JalaliDate(jy, jm, jd);
  }

  /// The Gregorian day of 1 Farvardin, which falls between 19 and 22 March.
  static DateTime _newYear(int year) {
    for (int day = 19; ; day++) {
      final date = DateTime(year + 621, 3, day);
      if (JalaliDate.fromDateTime(date).year == year) return date;
    }
  }

  static bool isLeapYear(int year) {
    final start = _newYear(year);
    final day366 = DateTime(start.year, start.month, start.day + 365);
    return JalaliDate.fromDateTime(day366).year == year;
  }

  static int monthLength(int year, int month) {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return isLeapYear(year) ? 30 : 29;
  }

  /// Midnight, local time, at the start of this day.
  DateTime toDateTime() {
    final start = _newYear(year);
    final daysBefore = month <= 7
        ? (month - 1) * 31
        : 186 + (month - 7) * 30;
    return DateTime(start.year, start.month, start.day + daysBefore + day - 1);
  }

  static const List<String> weekdayNamesFa = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
  ];

  /// 0 for Saturday, the first day of the Persian week, to 6 for Friday.
  int get weekdayIndex => (toDateTime().weekday + 1) % 7;

  String get weekdayNameFa => weekdayNamesFa[weekdayIndex];

  @override
  bool operator ==(Object other) =>
      other is JalaliDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  String get monthNameFa => monthNamesFa[month - 1];

  String formatLong({bool persianDigits = false}) {
    final text = '$day $monthNameFa $year';
    return persianDigits ? PersianUtils.toPersianDigits(text) : text;
  }

  String formatNumeric({bool persianDigits = false}) {
    final text =
        '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
    return persianDigits ? PersianUtils.toPersianDigits(text) : text;
  }
}

class PersianUtils {
  static const List<String> _ones = [
    '',
    'یک',
    'دو',
    'سه',
    'چهار',
    'پنج',
    'شش',
    'هفت',
    'هشت',
    'نه',
  ];
  static const List<String> _teens = [
    'ده',
    'یازده',
    'دوازده',
    'سیزده',
    'چهارده',
    'پانزده',
    'شانزده',
    'هفده',
    'هجده',
    'نوزده',
  ];
  static const List<String> _tens = [
    '',
    'ده',
    'بیست',
    'سی',
    'چهل',
    'پنجاه',
    'شصت',
    'هفتاد',
    'هشتاد',
    'نود',
  ];
  static const List<String> _hundreds = [
    '',
    'صد',
    'دویست',
    'سیصد',
    'چهارصد',
    'پانصد',
    'ششصد',
    'هفتصد',
    'هشتصد',
    'نهصد',
  ];
  static const List<String> _thousands = [
    '',
    'هزار',
    'میلیون',
    'میلیارد',
    'تریلیون',
    'کواتریلیون',
  ];

  static const List<String> _onesEn = [
    '',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
  ];
  static const List<String> _teensEn = [
    'ten',
    'eleven',
    'twelve',
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
  ];
  static const List<String> _tensEn = [
    '',
    'ten',
    'twenty',
    'thirty',
    'forty',
    'fifty',
    'sixty',
    'seventy',
    'eighty',
    'ninety',
  ];
  static const List<String> _thousandsEn = [
    '',
    'thousand',
    'million',
    'billion',
    'trillion',
    'quadrillion',
  ];

  static String numberToWords(int number) {
    if (number == 0) return 'صفر';
    if (number < 0) return 'منفی ${numberToWords(number.abs())}';

    final List<String> parts = [];
    int i = 0;
    int tempNumber = number;
    while (tempNumber > 0) {
      if (i >= _thousands.length) {
        return formatWithCommas(number.toString());
      }
      final int threeDigits = tempNumber % 1000;
      if (threeDigits != 0) {
        String s = _threeDigitsToWords(threeDigits);
        if (_thousands[i].isNotEmpty) {
          s = '$s ${_thousands[i]}';
        }
        parts.insert(0, s);
      }
      tempNumber ~/= 1000;
      i++;
    }

    return parts.join(' و ');
  }

  static String _threeDigitsToWords(int number) {
    final List<String> parts = [];
    final int h = number ~/ 100;
    final int t = (number % 100) ~/ 10;
    final int o = number % 10;

    if (h != 0) parts.add(_hundreds[h]);

    final int remainder = number % 100;
    if (remainder >= 10 && remainder < 20) {
      parts.add(_teens[remainder - 10]);
    } else {
      if (t != 0) parts.add(_tens[t]);
      if (o != 0) parts.add(_ones[o]);
    }

    return parts.join(' و ');
  }

  static String numberToWordsEn(int number) {
    if (number == 0) return 'Zero';
    if (number < 0) return 'Minus ${numberToWordsEn(number.abs()).toLowerCase()}';

    final List<String> parts = [];
    int i = 0;
    int tempNumber = number;
    while (tempNumber > 0) {
      if (i >= _thousandsEn.length) {
        return formatWithCommas(number.toString());
      }
      final int threeDigits = tempNumber % 1000;
      if (threeDigits != 0) {
        String s = _threeDigitsToWordsEn(threeDigits);
        if (_thousandsEn[i].isNotEmpty) {
          s = '$s ${_thousandsEn[i]}';
        }
        parts.insert(0, s);
      }
      tempNumber ~/= 1000;
      i++;
    }

    final result = parts.join(' ');
    if (result.isEmpty) return '';
    return result[0].toUpperCase() + result.substring(1);
  }

  static String _threeDigitsToWordsEn(int number) {
    final List<String> parts = [];
    final int h = number ~/ 100;
    final int t = (number % 100) ~/ 10;
    final int o = number % 10;

    if (h != 0) parts.add('${_onesEn[h]} hundred');

    final int remainder = number % 100;
    if (remainder >= 10 && remainder < 20) {
      parts.add(_teensEn[remainder - 10]);
    } else {
      if (t != 0 && o != 0) {
        parts.add('${_tensEn[t]}-${_onesEn[o]}');
      } else if (t != 0) {
        parts.add(_tensEn[t]);
      } else if (o != 0) {
        parts.add(_onesEn[o]);
      }
    }

    return parts.join(' ');
  }

  static String toEnglishDigits(String input) {
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var result = input;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
    }
    return result;
  }

  static String toPersianDigits(String input) {
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = input;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll('$i', fa[i]);
    }
    return result;
  }

  static String formatWithCommas(String input) {
    final String s = toEnglishDigits(input).replaceAll(',', '');
    if (s.isEmpty) return '';

    if (s.contains('.')) {
      final dotIndex = s.indexOf('.');
      final intPart = s.substring(0, dotIndex);
      final decPart = s.substring(dotIndex + 1);
      if (!RegExp(r'^\d+$').hasMatch(intPart) ||
          !RegExp(r'^\d+$').hasMatch(decPart)) {
        return input;
      }
      return '${_formatIntegerWithCommas(intPart)}.$decPart';
    }

    if (!RegExp(r'^\d+$').hasMatch(s)) return input;
    return _formatIntegerWithCommas(s);
  }

  static String _formatIntegerWithCommas(String s) {
    final chars = s.split('');
    final buffer = StringBuffer();
    final len = chars.length;
    for (int i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(chars[i]);
    }
    return buffer.toString();
  }

  static String formatAmount(double amount, {bool persianDigits = false}) {
    final absAmount = amount.abs();
    final bool isWhole = absAmount == absAmount.truncateToDouble();
    final raw =
        isWhole ? absAmount.toStringAsFixed(0) : absAmount.toStringAsFixed(1);
    final formatted = formatWithCommas(raw);
    return persianDigits ? toPersianDigits(formatted) : formatted;
  }

  static String formatCompactDate(
    DateTime date, {
    required bool isFa,
    bool persianDigits = false,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final d = DateTime(date.year, date.month, date.day);

    if (d == today) return isFa ? 'امروز' : 'Today';
    if (d == yesterday) return isFa ? 'دیروز' : 'Yesterday';

    if (isFa) {
      final j = JalaliDate.fromDateTime(date);
      final jNow = JalaliDate.fromDateTime(reference);
      final text = j.year == jNow.year
          ? '${j.day} ${j.monthNameFa}'
          : '${j.day} ${j.monthNameFa} ${j.year}';
      return persianDigits ? toPersianDigits(text) : text;
    }

    final monthName = JalaliDate.monthNamesEnShort[date.month - 1];
    if (date.year == reference.year) {
      return '$monthName ${date.day}';
    }
    return '$monthName ${date.day}, ${date.year}';
  }

  static String formatTime(DateTime date, {bool persianDigits = false}) {
    final text =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return persianDigits ? toPersianDigits(text) : text;
  }

  static String formatRelativeTime(
    DateTime date, {
    required bool isFa,
    bool persianDigits = false,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final diff = reference.difference(date);

    if (diff.inSeconds < 60 && !diff.isNegative) {
      return isFa ? 'همین الان' : 'Just now';
    }
    if (diff.inMinutes < 60 && !diff.isNegative) {
      final m = diff.inMinutes;
      final text = isFa ? '$m دقیقه پیش' : '${m}m ago';
      return persianDigits && isFa ? toPersianDigits(text) : text;
    }
    if (diff.inHours < 24 &&
        date.day == reference.day &&
        date.month == reference.month &&
        date.year == reference.year) {
      return formatTime(date, persianDigits: persianDigits && isFa);
    }
    return formatCompactDate(
      date,
      isFa: isFa,
      persianDigits: persianDigits && isFa,
      now: reference,
    );
  }
}
