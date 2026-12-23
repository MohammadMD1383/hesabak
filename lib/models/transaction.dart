enum TransactionType { debt, credit, event }

enum Currency { rial, toman }

double convertCurrencyAmount(double amount, Currency from, Currency to) {
  if (from == to) return amount;
  if (from == Currency.rial && to == Currency.toman) return amount / 10;
  return amount * 10;
}

class FinancialTransaction {
  final String id;
  final double? amount;
  final Currency? currency;
  final TransactionType type;
  final String? description;
  final DateTime dateTime;

  FinancialTransaction({
    required this.id,
    this.amount,
    this.currency,
    required this.type,
    this.description,
    required this.dateTime,
  });

  FinancialTransaction copyWith({
    String? id,
    double? amount,
    Currency? currency,
    TransactionType? type,
    String? description,
    bool clearDescription = false,
    DateTime? dateTime,
  }) {
    return FinancialTransaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      type: type ?? this.type,
      description: clearDescription ? null : (description ?? this.description),
      dateTime: dateTime ?? this.dateTime,
    );
  }

  Map<String, dynamic> toMap(String contactId) {
    return {
      'id': id,
      'contactId': contactId,
      'amount': amount,
      'currency': currency?.name,
      'type': type.name,
      'description': description,
      'dateTime': dateTime.toIso8601String(),
    };
  }

  factory FinancialTransaction.fromMap(Map<String, dynamic> map) {
    return FinancialTransaction(
      id: map['id'] as String,
      amount: (map['amount'] as num?)?.toDouble(),
      currency: map['currency'] != null
          ? Currency.values.firstWhere(
              (e) => e.name == map['currency'],
              orElse: () => Currency.rial,
            )
          : null,
      type: TransactionType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => TransactionType.debt,
      ),
      description: map['description'] as String?,
      dateTime: DateTime.parse(map['dateTime'] as String),
    );
  }

  double amountInCurrency(Currency targetCurrency) {
    final value = amount ?? 0;
    final sourceCurrency = currency ?? Currency.rial;
    return convertCurrencyAmount(value, sourceCurrency, targetCurrency);
  }
}
