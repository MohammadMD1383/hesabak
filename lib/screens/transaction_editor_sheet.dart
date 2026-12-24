import 'package:material_ui/material_ui.dart';
import '../models/transaction.dart';
import '../utils/app_text.dart';
import '../utils/currency_formatter.dart';
import '../utils/persian_utils.dart';
import '../widgets/button_group.dart';

/// Edits [transaction]. Resolves to the changed copy, or null if dismissed.
Future<FinancialTransaction?> showTransactionEditorSheet(
  BuildContext context, {
  required FinancialTransaction transaction,
  required Currency currency,
  required bool persianDigits,
  required List<ButtonGroupOption<TransactionType>> typeOptions,
}) {
  return showModalBottomSheet<FinancialTransaction>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _TransactionEditorSheet(
      transaction: transaction,
      currency: currency,
      persianDigits: persianDigits,
      typeOptions: typeOptions,
    ),
  );
}

class _TransactionEditorSheet extends StatefulWidget {
  const _TransactionEditorSheet({
    required this.transaction,
    required this.currency,
    required this.persianDigits,
    required this.typeOptions,
  });

  final FinancialTransaction transaction;
  final Currency currency;
  final bool persianDigits;
  final List<ButtonGroupOption<TransactionType>> typeOptions;

  @override
  State<_TransactionEditorSheet> createState() =>
      _TransactionEditorSheetState();
}

class _TransactionEditorSheetState extends State<_TransactionEditorSheet> {
  late final bool _isEvent = widget.transaction.type == TransactionType.event;
  late Currency _currency = widget.currency;
  late TransactionType _type = widget.transaction.type;
  late DateTime _date = widget.transaction.dateTime;
  late final _amount = TextEditingController(
    text: _isEvent
        ? ''
        : PersianUtils.formatAmount(
            widget.transaction.amountInCurrency(widget.currency),
            persianDigits: widget.persianDigits,
          ),
  );
  late final _note = TextEditingController(
    text: widget.transaction.description ?? '',
  );

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String get _rawAmount =>
      PersianUtils.toEnglishDigits(_amount.text).replaceAll(',', '');

  bool get _isValid => _isEvent
      ? _note.text.trim().isNotEmpty
      : (double.tryParse(_rawAmount) ?? 0) > 0;

  String get _currencyLabel => _currency == Currency.toman
      ? AppText.t(context, 'تومان', 'Toman')
      : AppText.t(context, 'ریال', 'Rial');

  String get _amountInWords {
    final value = int.tryParse(_rawAmount);
    if (value == null) return '';
    final words = AppText.isFa(context)
        ? PersianUtils.numberToWords(value)
        : PersianUtils.numberToWordsEn(value);
    return '$words $_currencyLabel';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  void _save() {
    if (!_isValid) return;
    final note = _note.text.trim();
    final FinancialTransaction updated;
    if (_isEvent) {
      updated = widget.transaction.copyWith(description: note, dateTime: _date);
    } else {
      updated = widget.transaction.copyWith(
        amount: convertCurrencyAmount(
          double.parse(_rawAmount),
          _currency,
          Currency.rial,
        ),
        currency: Currency.rial,
        type: _type,
        description: note.isEmpty ? null : note,
        clearDescription: note.isEmpty,
        dateTime: _date,
      );
    }
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isEvent
                  ? AppText.t(context, 'ویرایش رویداد', 'Edit Event')
                  : AppText.t(context, 'ویرایش تراکنش', 'Edit Transaction'),
              style: text.titleLargeEmphasized,
            ),
            const SizedBox(height: 14),
            if (!_isEvent) ...[
              ConnectedButtonGroup<TransactionType>(
                selected: _type,
                onChanged: (v) => setState(() => _type = v),
                options: widget.typeOptions,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  CurrencyTextInputFormatter(
                    persianDigits: widget.persianDigits,
                  ),
                ],
                onChanged: (_) => setState(() {}),
                style: text.titleMediumEmphasized,
                decoration: InputDecoration(
                  hintText: AppText.t(context, 'مبلغ', 'Amount'),
                  helperText: _amountInWords,
                  helperMaxLines: 2,
                  suffixIcon: TextButton(
                    onPressed: () => setState(
                      () => _currency = _currency == Currency.toman
                          ? Currency.rial
                          : Currency.toman,
                    ),
                    child: Text(_currencyLabel),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _note,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: _isEvent
                    ? AppText.t(context, 'متن رویداد...', 'Event text...')
                    : AppText.t(
                        context,
                        'توضیحات اختیاری...',
                        'Optional description...',
                      ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_rounded),
              label: Text(
                PersianUtils.formatCompactDate(
                  _date,
                  isFa: AppText.isFa(context),
                  persianDigits: widget.persianDigits,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppText.t(context, 'انصراف', 'Cancel')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isValid ? _save : null,
                    child: Text(AppText.t(context, 'ذخیره', 'Save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
