import '../models/contact.dart';
import '../models/transaction.dart';
import 'persian_utils.dart';

class StatementFormatter {
  static String formatContactStatement({
    required Contact contact,
    required Currency currency,
    required bool isFa,
    bool persianDigits = false,
  }) {
    final useFaDigits = isFa && persianDigits;
    final unit = currency == Currency.toman
        ? (isFa ? 'تومان' : 'Toman')
        : (isFa ? 'ریال' : 'Rial');
    final balance = contact.totalBalanceIn(currency);
    final totalCredit = contact.totalCreditIn(currency);
    final totalDebt = contact.totalDebtIn(currency);

    final statusLine = balance == 0
        ? (isFa ? 'وضعیت: تسویه ✅' : 'Status: Settled ✅')
        : balance > 0
            ? (isFa
                ? 'طلب من: ${PersianUtils.formatAmount(balance, persianDigits: useFaDigits)} $unit'
                : 'You are owed: ${PersianUtils.formatAmount(balance)} $unit')
            : (isFa
                ? 'بدهی من: ${PersianUtils.formatAmount(balance, persianDigits: useFaDigits)} $unit'
                : 'You owe: ${PersianUtils.formatAmount(balance)} $unit');

    final buffer = StringBuffer();
    if (isFa) {
      buffer.writeln('📊 گزارش حساب — ${contact.name}');
      buffer.writeln('────────────────────');
      buffer.writeln(statusLine);
      buffer.writeln(
          '• مجموع بستانکاری: ${PersianUtils.formatAmount(totalCredit, persianDigits: useFaDigits)} $unit');
      buffer.writeln(
          '• مجموع بدهکاری: ${PersianUtils.formatAmount(totalDebt, persianDigits: useFaDigits)} $unit');
    } else {
      buffer.writeln('📊 Account Statement — ${contact.name}');
      buffer.writeln('────────────────────');
      buffer.writeln(statusLine);
      buffer.writeln(
          '• Total credit: ${PersianUtils.formatAmount(totalCredit)} $unit');
      buffer.writeln(
          '• Total debt: ${PersianUtils.formatAmount(totalDebt)} $unit');
    }

    final sorted = List<FinancialTransaction>.from(contact.transactions)
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    if (sorted.isNotEmpty) {
      buffer.writeln();
      buffer.writeln(isFa ? 'تراکنش‌ها:' : 'Transactions:');
      final recent = sorted.length > 20 ? sorted.sublist(sorted.length - 20) : sorted;
      for (final t in recent) {
        final dateStr = isFa
            ? JalaliDate.fromDateTime(t.dateTime)
                .formatNumeric(persianDigits: useFaDigits)
            : '${t.dateTime.year}/${t.dateTime.month.toString().padLeft(2, '0')}/${t.dateTime.day.toString().padLeft(2, '0')}';
        if (t.type == TransactionType.event) {
          buffer.writeln('• [$dateStr] 📌 ${t.description ?? ''}');
        } else {
          final sign = t.type == TransactionType.credit ? '+' : '-';
          final amt = PersianUtils.formatAmount(
            t.amountInCurrency(currency),
            persianDigits: useFaDigits,
          );
          final desc = (t.description != null && t.description!.trim().isNotEmpty)
              ? ' — ${t.description!.trim()}'
              : '';
          buffer.writeln('• [$dateStr] $sign$amt $unit$desc');
        }
      }
    }

    buffer.writeln();
    buffer.write(isFa ? 'ساخته‌شده با حسابک' : 'Generated with Hesabak');
    return buffer.toString();
  }
}
