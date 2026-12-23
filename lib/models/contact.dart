import 'transaction.dart';

class Contact {
  final String id;
  final String name;
  final List<FinancialTransaction> transactions;
  final bool isPinned;
  final String? note;
  final int colorIndex;

  Contact({
    required this.id,
    required this.name,
    required this.transactions,
    this.isPinned = false,
    this.note,
    this.colorIndex = 0,
  });

  Contact copyWith({
    String? id,
    String? name,
    List<FinancialTransaction>? transactions,
    bool? isPinned,
    String? note,
    bool clearNote = false,
    int? colorIndex,
  }) {
    return Contact(
      id: id ?? this.id,
      name: name ?? this.name,
      transactions: transactions ?? this.transactions,
      isPinned: isPinned ?? this.isPinned,
      note: clearNote ? null : (note ?? this.note),
      colorIndex: colorIndex ?? this.colorIndex,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'isPinned': isPinned ? 1 : 0,
      'note': note,
      'colorIndex': colorIndex,
    };
  }

  factory Contact.fromMap(
    Map<String, dynamic> map,
    List<FinancialTransaction> transactions,
  ) {
    final rawPinned = map['isPinned'];
    final pinned = rawPinned is bool ? rawPinned : (rawPinned as num? ?? 0) != 0;
    return Contact(
      id: map['id'] as String,
      name: map['name'] as String,
      transactions: transactions,
      isPinned: pinned,
      note: map['note'] as String?,
      colorIndex: (map['colorIndex'] as num?)?.toInt() ?? 0,
    );
  }

  double get totalBalance => totalBalanceIn(Currency.toman);

  double totalBalanceIn(Currency targetCurrency) {
    double total = 0;
    for (final t in transactions) {
      if (t.type == TransactionType.event) continue;

      final convertedAmount = t.amountInCurrency(targetCurrency);
      if (t.type == TransactionType.credit) {
        // بستانکاری - سبز - طلب ما
        total += convertedAmount;
      } else {
        // بدهکاری - قرمز - بدهی ما
        total -= convertedAmount;
      }
    }
    return total;
  }

  double totalCreditIn(Currency targetCurrency) {
    double total = 0;
    for (final t in transactions) {
      if (t.type == TransactionType.credit) {
        total += t.amountInCurrency(targetCurrency);
      }
    }
    return total;
  }

  double totalDebtIn(Currency targetCurrency) {
    double total = 0;
    for (final t in transactions) {
      if (t.type == TransactionType.debt) {
        total += t.amountInCurrency(targetCurrency);
      }
    }
    return total;
  }

  int get financialTransactionCount =>
      transactions.where((t) => t.type != TransactionType.event).length;

  FinancialTransaction? get lastTransaction {
    if (transactions.isEmpty) return null;
    FinancialTransaction latest = transactions.first;
    for (final t in transactions) {
      if (t.dateTime.isAfter(latest.dateTime) ||
          (t.dateTime.isAtSameMomentAs(latest.dateTime) &&
              t.id.compareTo(latest.id) > 0)) {
        latest = t;
      }
    }
    return latest;
  }

  DateTime? get lastActivityAt => lastTransaction?.dateTime;

  String get avatarInitials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final words =
        trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final isLatin = RegExp(r'^[A-Za-z0-9]').hasMatch(trimmed);
    if (isLatin && words.length >= 2) {
      final first = words.first.characters.first;
      final second = words[1].characters.first;
      return '$first$second'.toUpperCase();
    }
    return trimmed.characters.first.toUpperCase();
  }
}

extension _StringCharactersCompat on String {
  Iterable<String> get characters => runes.map((r) => String.fromCharCode(r));
}
