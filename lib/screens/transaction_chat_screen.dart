import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../utils/app_text.dart';
import '../utils/currency_formatter.dart';
import '../utils/persian_utils.dart';
import '../utils/statement_formatter.dart';
import '../widgets/balance_visuals.dart';
import '../widgets/button_group.dart';
import '../widgets/celebration.dart';
import '../widgets/segmented_list.dart';
import '../widgets/shapes.dart';

class TransactionChatScreen extends StatefulWidget {
  final Contact contact;
  final bool usePersianDigits;

  const TransactionChatScreen({
    super.key,
    required this.contact,
    this.usePersianDigits = false,
  });

  @override
  State<TransactionChatScreen> createState() => _TransactionChatScreenState();
}

class _TransactionChatScreenState extends State<TransactionChatScreen> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _messagesScrollController = ScrollController();

  TransactionType _selectedType = TransactionType.debt;
  Currency _selectedCurrency = Currency.toman;
  Currency _defaultCurrency = Currency.toman;
  bool _usePersianDigits = false;
  bool _isSettingsLoading = true;
  bool _isSearching = false;
  String _searchQuery = '';
  TransactionType? _typeFilter;
  DateTime? _customDate;
  String _amountInWords = '';
  int _celebrationCount = 0;
  int _sendCount = 0;

  /// Last non-zero balance, shown while the settle card animates away.
  double _settleBalance = 0;

  /// Entries added while this screen is open. They spring in from the
  /// composer instead of using the list entrance.
  final Set<String> _freshIds = {};

  @override
  void initState() {
    super.initState();
    _usePersianDigits = widget.usePersianDigits;
    _amountController.addListener(_updateAmountInWords);
    _loadDefaultCurrency();
  }

  @override
  void dispose() {
    _amountController.removeListener(_updateAmountInWords);
    _amountController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    _messagesScrollController.dispose();
    super.dispose();
  }

  bool get _faDigits => AppText.isFa(context) && _usePersianDigits;

  void _scrollToBottom() {
    if (!_messagesScrollController.hasClients) return;
    _messagesScrollController.animateTo(
      _messagesScrollController.position.minScrollExtent,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _updateAmountInWords() {
    final String text = PersianUtils.toEnglishDigits(
      _amountController.text,
    ).replaceAll(',', '');
    if (text.isEmpty) {
      if (_amountInWords.isNotEmpty) {
        setState(() => _amountInWords = '');
      }
      return;
    }

    final int? amount = int.tryParse(text);
    if (amount != null) {
      final isFa = AppText.isFa(context);
      final words = isFa
          ? PersianUtils.numberToWords(amount)
          : PersianUtils.numberToWordsEn(amount);
      final unit = _selectedCurrency == Currency.toman
          ? AppText.t(context, 'تومان', 'Toman')
          : AppText.t(context, 'ریال', 'Rial');
      setState(() {
        _amountInWords = '$words $unit';
      });
    } else if (_amountInWords.isNotEmpty) {
      setState(() => _amountInWords = '');
    }
  }

  Future<void> _loadDefaultCurrency() async {
    final currency = await DatabaseHelper.instance.getDefaultCurrency();
    final persianDigits = await DatabaseHelper.instance.getUsePersianDigits();
    if (!mounted) return;

    setState(() {
      _defaultCurrency = currency;
      _selectedCurrency = currency;
      _usePersianDigits = persianDigits;
      _isSettingsLoading = false;
    });
    _updateAmountInWords();
  }

  String _currencyLabel([Currency? currency]) {
    final c = currency ?? _defaultCurrency;
    return c == Currency.toman
        ? AppText.t(context, 'تومان', 'Toman')
        : AppText.t(context, 'ریال', 'Rial');
  }

  String _formatAmount(double amount) {
    return PersianUtils.formatAmount(amount, persianDigits: _faDigits);
  }

  List<FinancialTransaction> _sortedTransactions() {
    final sorted = List<FinancialTransaction>.from(widget.contact.transactions)
      ..sort((a, b) {
        final byDate = a.dateTime.compareTo(b.dateTime);
        if (byDate != 0) return byDate;
        return a.id.compareTo(b.id);
      });
    return sorted;
  }

  void _addQuickAmount(int delta) {
    HapticFeedback.selectionClick();
    final raw = PersianUtils.toEnglishDigits(
      _amountController.text,
    ).replaceAll(',', '');
    final current = int.tryParse(raw) ?? 0;
    final next = current + delta;
    final formatted = PersianUtils.formatWithCommas(next.toString());
    _amountController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DateTime(2015),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _customDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        now.hour,
        now.minute,
      );
    });
  }

  Future<void> _addTransaction() async {
    final previousBalance = widget.contact.totalBalanceIn(_defaultCurrency);
    FinancialTransaction? newTransaction;
    final timestamp = _customDate ?? DateTime.now();

    if (_selectedType == TransactionType.event) {
      if (_descriptionController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(
                context,
                'لطفاً متن رویداد را وارد کنید',
                'Please enter event text',
              ),
            ),
          ),
        );
        return;
      }

      newTransaction = FinancialTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: TransactionType.event,
        description: _descriptionController.text.trim(),
        dateTime: timestamp,
      );
    } else {
      final String text = PersianUtils.toEnglishDigits(
        _amountController.text,
      ).replaceAll(',', '');
      final double? enteredAmount = double.tryParse(text);
      if (enteredAmount == null || enteredAmount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(
                context,
                'لطفاً مبلغ معتبری وارد کنید',
                'Please enter a valid amount',
              ),
            ),
          ),
        );
        return;
      }

      final convertedAmount = convertCurrencyAmount(
        enteredAmount,
        _selectedCurrency,
        Currency.rial,
      );

      newTransaction = FinancialTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        amount: convertedAmount,
        currency: Currency.rial,
        type: _selectedType,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        dateTime: timestamp,
      );
    }

    await DatabaseHelper.instance.insertTransaction(
      newTransaction,
      widget.contact.id,
    );
    if (!mounted) return;

    HapticFeedback.mediumImpact();
    setState(() {
      widget.contact.transactions.add(newTransaction!);
      _freshIds.add(newTransaction.id);
      _sendCount++;
      _customDate = null;
      final newBalance = widget.contact.totalBalanceIn(_defaultCurrency);
      if (previousBalance != 0 && newBalance == 0) {
        _celebrationCount++;
        HapticFeedback.heavyImpact();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    _amountController.clear();
    _descriptionController.clear();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _quickSettle() async {
    final balanceRial = widget.contact.totalBalanceIn(Currency.rial);
    if (balanceRial == 0) return;
    // Otherwise closing the dialog hands focus back and reopens the keyboard.
    FocusManager.instance.primaryFocus?.unfocus();

    final balanceDefault = widget.contact.totalBalanceIn(_defaultCurrency);
    final settleType = balanceRial > 0
        ? TransactionType.debt
        : TransactionType.credit;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
          title: Text(AppText.t(context, 'تسویه سریع حساب', 'Quick Settle')),
          content: Text(
            AppText.t(
              context,
              'یک تراکنش ${settleType == TransactionType.debt ? 'بدهکاری' : 'بستانکاری'} به مبلغ ${_formatAmount(balanceDefault.abs())} ${_currencyLabel()} با توضیح «تسویه حساب» ثبت می‌شود تا تراز صفر شود. تایید می‌کنید؟',
              'Record a ${settleType == TransactionType.debt ? 'debt' : 'credit'} entry of ${_formatAmount(balanceDefault.abs())} ${_currencyLabel()} ("Settlement") to bring the balance to zero?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppText.t(context, 'انصراف', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppText.t(context, 'تسویه کن', 'Settle Now')),
            ),
          ],
        ),
      ),
    );

    if (confirm != true || !mounted) return;

    final tx = FinancialTransaction(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      amount: balanceRial.abs(),
      currency: Currency.rial,
      type: settleType,
      description: AppText.t(context, 'تسویه حساب ✅', 'Account settled ✅'),
      dateTime: DateTime.now(),
    );

    await DatabaseHelper.instance.insertTransaction(tx, widget.contact.id);
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    setState(() {
      widget.contact.transactions.add(tx);
      _freshIds.add(tx.id);
      _celebrationCount++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  Future<void> _copyStatement() async {
    final text = StatementFormatter.formatContactStatement(
      contact: widget.contact,
      currency: _defaultCurrency,
      isFa: AppText.isFa(context),
      persianDigits: _usePersianDigits,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppText.t(
            context,
            'خلاصه حساب کپی شد — آماده ارسال در پیام‌رسان',
            'Account statement copied to clipboard',
          ),
        ),
      ),
    );
  }

  ({double credit, double debt, double net}) _computeStateUpTo(
    FinancialTransaction transaction,
  ) {
    final sorted = _sortedTransactions();
    final index = sorted.indexWhere((t) => t.id == transaction.id);
    if (index == -1) return (credit: 0, debt: 0, net: 0);

    double totalCredit = 0;
    double totalDebt = 0;
    for (var i = 0; i <= index; i++) {
      final t = sorted[i];
      if (t.type == TransactionType.event) continue;
      final amount = t.amountInCurrency(_defaultCurrency);
      if (t.type == TransactionType.credit) {
        totalCredit += amount;
      } else {
        totalDebt += amount;
      }
    }
    return (credit: totalCredit, debt: totalDebt, net: totalCredit - totalDebt);
  }

  Future<void> _duplicateTransaction(FinancialTransaction transaction) async {
    final duplicate = transaction.copyWith(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateTime: DateTime.now(),
    );
    await DatabaseHelper.instance.insertTransaction(
      duplicate,
      widget.contact.id,
    );
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      widget.contact.transactions.add(duplicate);
      _freshIds.add(duplicate.id);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _showTransactionSheet(FinancialTransaction transaction) {
    HapticFeedback.selectionClick();
    final state = _computeStateUpTo(transaction);
    final isEvent = transaction.type == TransactionType.event;
    final style = _TypeStyle.of(context, transaction.type);
    final description = transaction.description?.trim() ?? '';
    final otherCurrency = _defaultCurrency == Currency.toman
        ? Currency.rial
        : Currency.toman;

    final dateLabel = AppText.isFa(context)
        ? JalaliDate.fromDateTime(
            transaction.dateTime,
          ).formatLong(persianDigits: _faDigits)
        : '${JalaliDate.monthNamesEnShort[transaction.dateTime.month - 1]} ${transaction.dateTime.day}, ${transaction.dateTime.year}';
    final timeLabel = PersianUtils.formatTime(
      transaction.dateTime,
      persianDigits: _faDigits,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        final text = Theme.of(sheetContext).textTheme;
        final ledger = LedgerColors.of(sheetContext);
        final muted = scheme.onSurfaceVariant;

        Widget balanceLine(String label, String value, Color color) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: text.bodyMedium?.copyWith(color: muted),
              ),
            ),
            Text(
              value,
              style: text.titleSmallEmphasized?.copyWith(color: color),
            ),
          ],
        );

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpringValue(
                  from: 0,
                  value: 1,
                  spring: Springs.expressiveDefaultSpatial,
                  builder: (context, t, _) => Transform.scale(
                    scale: 0.3 + 0.7 * t,
                    child: ShapeIcon(
                      icon: style.icon,
                      shape: style.shape,
                      color: style.color,
                      onColor: style.onColor,
                      size: 76,
                      turns: (1 - t) * -0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!isEvent) ...[
                  Text(
                    '${_formatAmount(transaction.amountInCurrency(_defaultCurrency))} ${_currencyLabel()}',
                    textAlign: TextAlign.center,
                    style: text.headlineMediumEmphasized?.copyWith(
                      color: style.color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${_formatAmount(transaction.amountInCurrency(otherCurrency))} ${_currencyLabel(otherCurrency)}',
                    style: text.bodyMedium?.copyWith(color: muted),
                  ),
                ],
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${style.longLabel} · $dateLabel · $timeLabel',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 20),
                Entrance(
                  index: 1,
                  offset: 28,
                  child: ListSegment(
                    last: false,
                    color: scheme.surfaceContainerHigh,
                    child: Column(
                      children: [
                        balanceLine(
                          AppText.t(context, 'بستانکاری', 'Credit'),
                          '${_formatAmount(state.credit)} ${_currencyLabel()}',
                          ledger.credit,
                        ),
                        const SizedBox(height: 8),
                        balanceLine(
                          AppText.t(context, 'بدهکاری', 'Debt'),
                          '${_formatAmount(state.debt)} ${_currencyLabel()}',
                          ledger.debt,
                        ),
                      ],
                    ),
                  ),
                ),
                Entrance(
                  index: 2,
                  offset: 28,
                  child: ListSegment(
                    first: false,
                    color: scheme.surfaceContainerHigh,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppText.t(
                              context,
                              'وضعیت حساب تا این تراکنش',
                              'Running balance up to here',
                            ),
                            style: text.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              state.net == 0
                                  ? AppText.t(context, 'تسویه', 'Settled')
                                  : '${_formatAmount(state.net.abs())} ${_currencyLabel()}',
                              style: text.titleMediumEmphasized?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: state.net == 0
                                    ? muted
                                    : (state.net > 0
                                          ? ledger.credit
                                          : ledger.debt),
                              ),
                            ),
                            if (state.net != 0)
                              Text(
                                state.net > 0
                                    ? AppText.t(
                                        context,
                                        'طلب شما',
                                        'You are owed',
                                      )
                                    : AppText.t(context, 'بدهی شما', 'You owe'),
                                style: text.labelMedium?.copyWith(color: muted),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Entrance(
                  index: 3,
                  offset: 28,
                  child: Row(
                    children: [
                      Expanded(
                        child: _SheetButton(
                          icon: Icons.edit_rounded,
                          label: AppText.t(context, 'ویرایش', 'Edit'),
                          color: scheme.primary,
                          onColor: scheme.onPrimary,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _editTransaction(transaction);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _SheetButton(
                          icon: Icons.copy_rounded,
                          label: AppText.t(context, 'تکرار', 'Duplicate'),
                          color: scheme.secondaryContainer,
                          onColor: scheme.onSecondaryContainer,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _duplicateTransaction(transaction);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _SheetButton(
                          icon: Icons.delete_outline_rounded,
                          label: AppText.t(context, 'حذف', 'Delete'),
                          color: ledger.debtContainer,
                          onColor: ledger.onDebtContainer,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _deleteTransaction(transaction);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _deleteTransaction(FinancialTransaction transaction) {
    final ledger = LedgerColors.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
          icon: Icon(Icons.delete_outline_rounded, color: ledger.debt),
          title: Text(AppText.t(context, 'حذف تراکنش', 'Delete Transaction')),
          content: Text(
            AppText.t(
              context,
              'آیا از حذف این تراکنش مطمئن هستید؟',
              'Are you sure you want to delete this transaction?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppText.t(context, 'انصراف', 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ledger.debt,
                foregroundColor: ledger.onDebt,
              ),
              onPressed: () async {
                await DatabaseHelper.instance.deleteTransaction(transaction.id);
                if (!mounted) return;
                setState(() {
                  widget.contact.transactions.removeWhere(
                    (t) => t.id == transaction.id,
                  );
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
              },
              child: Text(AppText.t(context, 'حذف', 'Delete')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editTransaction(FinancialTransaction transaction) async {
    if (transaction.type == TransactionType.event) {
      await _editEventTransaction(transaction);
      return;
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final debtStyle = _TypeStyle.of(context, TransactionType.debt);
    final creditStyle = _TypeStyle.of(context, TransactionType.credit);
    final TextEditingController amountController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController(
      text: transaction.description ?? '',
    );

    Currency editCurrency = _defaultCurrency;
    TransactionType editType = transaction.type;
    DateTime editDate = transaction.dateTime;
    final double initialAmount = transaction.amountInCurrency(editCurrency);
    amountController.text = PersianUtils.formatAmount(initialAmount);
    String amountInWords = '';

    void updateWords() {
      final raw = PersianUtils.toEnglishDigits(
        amountController.text,
      ).replaceAll(',', '');
      final int? value = int.tryParse(raw);
      if (value == null) {
        amountInWords = '';
        return;
      }
      final words = AppText.isFa(context)
          ? PersianUtils.numberToWords(value)
          : PersianUtils.numberToWordsEn(value);
      amountInWords = '$words ${_currencyLabel(editCurrency)}';
    }

    updateWords();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                AppText.t(context, 'ویرایش تراکنش', 'Edit Transaction'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConnectedButtonGroup<TransactionType>(
                      selected: editType,
                      onChanged: (v) => setDialogState(() => editType = v),
                      options: [debtStyle.option, creditStyle.option],
                    ),
                    const SizedBox(height: 12),
                    if (amountInWords.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          amountInWords,
                          style: text.bodyMediumEmphasized?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [CurrencyTextInputFormatter()],
                      onChanged: (_) => setDialogState(updateWords),
                      decoration: InputDecoration(
                        hintText: AppText.t(context, 'مبلغ', 'Amount'),
                        suffixIcon: TextButton(
                          onPressed: () {
                            setDialogState(() {
                              editCurrency = editCurrency == Currency.toman
                                  ? Currency.rial
                                  : Currency.toman;
                              updateWords();
                            });
                          },
                          child: Text(_currencyLabel(editCurrency)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descriptionController,
                      decoration: InputDecoration(
                        hintText: AppText.t(
                          context,
                          'توضیحات اختیاری...',
                          'Optional description...',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: editDate,
                          firstDate: DateTime(2015),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            editDate = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              editDate.hour,
                              editDate.minute,
                            );
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(
                        PersianUtils.formatCompactDate(
                          editDate,
                          isFa: AppText.isFa(context),
                          persianDigits: _faDigits,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(AppText.t(context, 'انصراف', 'Cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(AppText.t(context, 'ذخیره', 'Save')),
                ),
              ],
            );
          },
        ),
      ),
    );

    if (result != true) return;

    final String raw = PersianUtils.toEnglishDigits(
      amountController.text,
    ).replaceAll(',', '');
    final double? enteredAmount = double.tryParse(raw);
    if (enteredAmount == null || enteredAmount <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'لطفاً مبلغ معتبری وارد کنید',
              'Please enter a valid amount',
            ),
          ),
        ),
      );
      return;
    }

    final convertedAmount = convertCurrencyAmount(
      enteredAmount,
      editCurrency,
      Currency.rial,
    );

    final updated = transaction.copyWith(
      amount: convertedAmount,
      currency: Currency.rial,
      type: editType,
      description: descriptionController.text.trim().isEmpty
          ? null
          : descriptionController.text.trim(),
      clearDescription: descriptionController.text.trim().isEmpty,
      dateTime: editDate,
    );

    await DatabaseHelper.instance.updateTransaction(updated, widget.contact.id);
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      final index = widget.contact.transactions.indexWhere(
        (t) => t.id == transaction.id,
      );
      if (index != -1) {
        widget.contact.transactions[index] = updated;
      }
    });
  }

  Future<void> _editEventTransaction(FinancialTransaction transaction) async {
    final TextEditingController descriptionController = TextEditingController(
      text: transaction.description ?? '',
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
          title: Text(AppText.t(context, 'ویرایش رویداد', 'Edit Event')),
          content: TextField(
            controller: descriptionController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: AppText.t(context, 'متن رویداد...', 'Event text...'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppText.t(context, 'انصراف', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppText.t(context, 'ذخیره', 'Save')),
            ),
          ],
        ),
      ),
    );

    if (result != true) return;
    final text = descriptionController.text.trim();
    if (text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'لطفاً متن رویداد را وارد کنید',
              'Please enter event text',
            ),
          ),
        ),
      );
      return;
    }

    final updated = transaction.copyWith(description: text);
    await DatabaseHelper.instance.updateTransaction(updated, widget.contact.id);
    if (!mounted) return;
    setState(() {
      final index = widget.contact.transactions.indexWhere(
        (t) => t.id == transaction.id,
      );
      if (index != -1) {
        widget.contact.transactions[index] = updated;
      }
    });
  }

  List<dynamic> _getGroupedItems() {
    final List<dynamic> items = [];
    String? previousDate;
    final q = _searchQuery.trim().toLowerCase();

    final filtered =
        widget.contact.transactions.where((t) {
          if (_typeFilter != null && t.type != _typeFilter) return false;
          if (q.isNotEmpty) {
            final descMatch = (t.description ?? '').toLowerCase().contains(q);
            final amtMatch =
                t.type != TransactionType.event &&
                _formatAmount(
                  t.amountInCurrency(_defaultCurrency),
                ).toLowerCase().contains(q);
            if (!descMatch && !amtMatch) return false;
          }
          return true;
        }).toList()..sort((a, b) {
          final byDate = b.dateTime.compareTo(a.dateTime);
          if (byDate != 0) return byDate;
          return b.id.compareTo(a.id);
        });

    for (final t in filtered) {
      final dateStr = PersianUtils.formatCompactDate(
        t.dateTime,
        isFa: AppText.isFa(context),
        persianDigits: _faDigits,
      );
      if (previousDate == null || previousDate == dateStr) {
        items.add(t);
      } else {
        items.add(previousDate);
        items.add(t);
      }
      previousDate = dateStr;
    }

    if (previousDate != null) {
      items.add(previousDate);
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    if (_isSettingsLoading) {
      return const Scaffold(body: Center(child: LoadingIndicator.contained()));
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final balance = widget.contact.totalBalanceIn(_defaultCurrency);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (balance != 0) _settleBalance = balance;
    final balanceStyle = text.bodyMediumEmphasized?.copyWith(
      color: balance == 0
          ? scheme.onSurfaceVariant
          : (balance > 0 ? ledger.credit : ledger.debt),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: 0,
        title: Row(
          children: [
            ContactAvatar(
              contactId: widget.contact.id,
              initials: widget.contact.avatarInitials,
              colorIndex: widget.contact.colorIndex,
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.contact.name,
                    style: text.titleMediumEmphasized,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (balance == 0)
                    Text(
                      AppText.t(context, 'تسویه', 'Settled'),
                      style: balanceStyle,
                    )
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedAmount(
                        amount: balance.abs(),
                        prefix: balance > 0
                            ? '${AppText.t(context, 'طلب شما', 'You are owed')}: '
                            : '${AppText.t(context, 'بدهی شما', 'You owe')}: ',
                        suffix: _currencyLabel(),
                        persianDigits: _faDigits,
                        style: balanceStyle,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            isSelected: _isSearching,
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  _searchQuery = '';
                  _typeFilter = null;
                }
              });
            },
            icon: const Icon(Icons.search_rounded),
            selectedIcon: const Icon(Icons.close_rounded),
            tooltip: AppText.t(context, 'جستجو', 'Search'),
          ),
          IconButton(
            onPressed: _copyStatement,
            icon: const Icon(Icons.content_copy_rounded),
            tooltip: AppText.t(context, 'کپی گزارش', 'Copy Statement'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  SpringReveal(visible: _isSearching, child: _buildSearch()),
                  SpringReveal(
                    visible: balance != 0 && !keyboardOpen,
                    child: _buildSettleCard(_settleBalance),
                  ),
                  Expanded(
                    // With the keyboard open on a short phone the composer
                    // can be taller than what is left, so it scrolls.
                    child: LayoutBuilder(
                      builder: (context, constraints) => Column(
                        children: [
                          Expanded(child: _buildTimeline()),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: constraints.maxHeight,
                            ),
                            child: SingleChildScrollView(
                              reverse: true,
                              child: _buildComposer(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(child: Celebration(triggerCount: _celebrationCount)),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: AppText.t(
                context,
                'جستجو در توضیحات یا مبلغ...',
                'Search descriptions or amounts...',
              ),
              prefixIcon: const Padding(
                padding: EdgeInsetsDirectional.only(start: 18, end: 12),
                child: Icon(Icons.search_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ConnectedButtonGroup<TransactionType?>(
            height: 40,
            selected: _typeFilter,
            onChanged: (v) => setState(() => _typeFilter = v),
            options: [
              ButtonGroupOption(
                value: null,
                label: AppText.t(context, 'همه', 'All'),
              ),
              for (final type in TransactionType.values)
                _TypeStyle.of(context, type).option,
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSettleCard(double balance) {
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final name = widget.contact.name;
    final owed = balance > 0;
    final container = owed ? ledger.creditContainer : ledger.debtContainer;
    final onContainer = owed
        ? ledger.onCreditContainer
        : ledger.onDebtContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 10, 10),
        decoration: BoxDecoration(
          color: container,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                owed
                    ? AppText.t(
                        context,
                        '$name به شما بدهکار است',
                        '$name owes you',
                      )
                    : AppText.t(
                        context,
                        'شما به $name بدهکارید',
                        'You owe $name',
                      ),
                style: text.titleSmallEmphasized?.copyWith(color: onContainer),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: owed ? ledger.credit : ledger.debt,
                foregroundColor: owed ? ledger.onCredit : ledger.onDebt,
              ),
              onPressed: _quickSettle,
              icon: const Icon(Icons.done_all_rounded),
              label: Text(AppText.t(context, 'تسویه سریع', 'Settle')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline() {
    if (widget.contact.transactions.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_rounded,
        title: AppText.t(
          context,
          'هنوز تراکنشی ثبت نشده است',
          'No transactions yet',
        ),
        subtitle: AppText.t(
          context,
          'اولین بدهکاری، بستانکاری یا رویداد را از کادر پایین ثبت کنید.',
          'Log your first debt, credit, or milestone event below.',
        ),
      );
    }
    final items = _getGroupedItems();
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: AppText.t(context, 'نتیجه‌ای یافت نشد', 'No matching entries'),
        subtitle: AppText.t(
          context,
          'فیلتر یا متن جستجو را تغییر دهید.',
          'Try a different search query or filter.',
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    String keyOf(dynamic item) =>
        item is FinancialTransaction ? 'tx_${item.id}' : 'date_$item';

    return ListView.builder(
      controller: _messagesScrollController,
      reverse: true,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: items.length,
      // Keeps settled bubbles still when a new entry shifts every index.
      findChildIndexCallback: (key) {
        final value = (key as ValueKey<String>).value;
        final index = items.indexWhere((item) => keyOf(item) == value);
        return index == -1 ? null : index;
      },
      itemBuilder: (context, index) {
        final item = items[index];
        final key = ValueKey(keyOf(item));

        if (item is! FinancialTransaction) {
          return Center(
            key: key,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                item as String,
                style: text.labelLargeEmphasized?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        }

        final isEvent = item.type == TransactionType.event;
        final Widget bubble = isEvent
            ? _EventBubble(
                text: item.description ?? '',
                onTap: () => _showTransactionSheet(item),
              )
            : _TransactionBubble(
                transaction: item,
                amount: _formatAmount(item.amountInCurrency(_defaultCurrency)),
                unit: _currencyLabel(),
                time: PersianUtils.formatTime(
                  item.dateTime,
                  persianDigits: _faDigits,
                ),
                onTap: () => _showTransactionSheet(item),
              );

        if (!_freshIds.contains(item.id)) {
          return Entrance(key: key, index: index, offset: 40, child: bubble);
        }
        return SpringValue(
          key: key,
          from: 0,
          value: 1,
          spring: Springs.expressiveDefaultSpatial,
          child: bubble,
          builder: (context, t, child) => Align(
            heightFactor: t.clamp(0.0, 1.0),
            alignment: Alignment.topCenter,
            child: Opacity(
              opacity: (t * 2).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.3 + 0.7 * t,
                alignment: switch (item.type) {
                  TransactionType.debt => Alignment.bottomLeft,
                  TransactionType.credit => Alignment.bottomRight,
                  TransactionType.event => Alignment.bottomCenter,
                },
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildComposer() {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final style = _TypeStyle.of(context, _selectedType);
    final isEvent = _selectedType == TransactionType.event;
    final hasAmount = _amountController.text.isNotEmpty;

    final quickSteps = _selectedCurrency == Currency.toman
        ? const [
            (label: '+10K', value: 10000),
            (label: '+50K', value: 50000),
            (label: '+100K', value: 100000),
            (label: '+500K', value: 500000),
            (label: '+1M', value: 1000000),
          ]
        : const [
            (label: '+100K', value: 100000),
            (label: '+500K', value: 500000),
            (label: '+1M', value: 1000000),
            (label: '+5M', value: 5000000),
            (label: '+10M', value: 10000000),
          ];

    return Material(
      color: scheme.surfaceContainer,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          14,
          14,
          MediaQuery.paddingOf(context).bottom + 10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConnectedButtonGroup<TransactionType>(
              height: 44,
              selected: _selectedType,
              onChanged: (type) {
                setState(() => _selectedType = type);
                _updateAmountInWords();
              },
              options: [
                for (final type in TransactionType.values)
                  _TypeStyle.of(context, type).option,
              ],
            ),
            SpringReveal(
              visible: !isEvent,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [CurrencyTextInputFormatter()],
                    style: text.headlineSmallEmphasized?.copyWith(
                      color: style.color,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      hintText: AppText.t(context, 'مبلغ', 'Amount'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 11,
                      ),
                      suffixIcon: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Center(
                          widthFactor: 1,
                          child: FilledButton.tonal(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _selectedCurrency =
                                    _selectedCurrency == Currency.toman
                                    ? Currency.rial
                                    : Currency.toman;
                              });
                              _updateAmountInWords();
                            },
                            child: Text(_currencyLabel(_selectedCurrency)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SpringReveal(
                    visible: _amountInWords.isNotEmpty,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(
                          _amountInWords,
                          style: text.bodySmallEmphasized?.copyWith(
                            color: style.color,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        if (hasAmount) ...[
                          _QuickChip(
                            onTap: _amountController.clear,
                            color: scheme.errorContainer,
                            onColor: scheme.onErrorContainer,
                            tooltip: AppText.t(context, 'پاک کردن', 'Clear'),
                            icon: Icons.backspace_outlined,
                          ),
                          const SizedBox(width: 6),
                        ],
                        _QuickChip(
                          onTap: _pickCustomDate,
                          color: _customDate == null
                              ? scheme.surfaceContainerHighest
                              : scheme.primary,
                          onColor: _customDate == null
                              ? scheme.onSurfaceVariant
                              : scheme.onPrimary,
                          tooltip: AppText.t(context, 'تاریخ', 'Date'),
                          icon: Icons.calendar_today_rounded,
                          label: _customDate == null
                              ? null
                              : PersianUtils.formatCompactDate(
                                  _customDate!,
                                  isFa: AppText.isFa(context),
                                  persianDigits: _faDigits,
                                ),
                        ),
                        for (final step in quickSteps) ...[
                          const SizedBox(width: 6),
                          _QuickChip(
                            onTap: () => _addQuickAmount(step.value),
                            color: scheme.surfaceContainerHighest,
                            onColor: scheme.onSurfaceVariant,
                            // Isolated so the plus sign stays on the left.
                            label: '\u2066${step.label}\u2069',
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _descriptionController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _addTransaction(),
                    decoration: InputDecoration(
                      hintText: isEvent
                          ? AppText.t(
                              context,
                              'متن رویداد را بنویسید...',
                              'Write an event note...',
                            )
                          : AppText.t(
                              context,
                              'توضیحات (شام، کرایه...)',
                              'Note (dinner, ride...)',
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _SendButton(
                  style: style,
                  sendCount: _sendCount,
                  onTap: _addTransaction,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Look of each entry type, shared by bubbles, filters and the composer.
class _TypeStyle {
  const _TypeStyle({
    required this.type,
    required this.label,
    required this.longLabel,
    required this.icon,
    required this.shape,
    required this.color,
    required this.onColor,
    required this.container,
    required this.onContainer,
  });

  factory _TypeStyle.of(BuildContext context, TransactionType type) {
    final scheme = Theme.of(context).colorScheme;
    final ledger = LedgerColors.of(context);
    return switch (type) {
      TransactionType.debt => _TypeStyle(
        type: type,
        label: AppText.t(context, 'بدهکار', 'Debt'),
        longLabel: AppText.t(context, 'بدهکاری', 'Debt'),
        icon: Icons.north_east_rounded,
        shape: MaterialShapes.cookie4Sided,
        color: ledger.debt,
        onColor: ledger.onDebt,
        container: ledger.debtContainer,
        onContainer: ledger.onDebtContainer,
      ),
      TransactionType.credit => _TypeStyle(
        type: type,
        label: AppText.t(context, 'بستانکار', 'Credit'),
        longLabel: AppText.t(context, 'بستانکاری', 'Credit'),
        icon: Icons.south_west_rounded,
        shape: MaterialShapes.cookie9Sided,
        color: ledger.credit,
        onColor: ledger.onCredit,
        container: ledger.creditContainer,
        onContainer: ledger.onCreditContainer,
      ),
      TransactionType.event => _TypeStyle(
        type: type,
        label: AppText.t(context, 'رویداد', 'Event'),
        longLabel: AppText.t(context, 'رویداد', 'Event'),
        icon: Icons.auto_awesome_rounded,
        shape: MaterialShapes.softBurst,
        color: scheme.tertiary,
        onColor: scheme.onTertiary,
        container: scheme.tertiaryContainer,
        onContainer: scheme.onTertiaryContainer,
      ),
    };
  }

  final TransactionType type;
  final String label;
  final String longLabel;
  final IconData icon;
  final RoundedPolygon shape;
  final Color color;
  final Color onColor;
  final Color container;
  final Color onContainer;

  ButtonGroupOption<TransactionType> get option => ButtonGroupOption(
    value: type,
    label: label,
    icon: icon,
    color: color,
    onColor: onColor,
  );
}

/// Shrinks slightly while pressed, then springs back.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.builder});

  final Widget Function(ValueChanged<bool> onHighlight) builder;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return SpringValue(
      value: _pressed ? 0.95 : 1,
      child: widget.builder((v) => setState(() => _pressed = v)),
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
    );
  }
}

class _TransactionBubble extends StatelessWidget {
  const _TransactionBubble({
    required this.transaction,
    required this.amount,
    required this.unit,
    required this.time,
    required this.onTap,
  });

  final FinancialTransaction transaction;
  final String amount;
  final String unit;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = _TypeStyle.of(context, transaction.type);
    final isDebt = transaction.type == TransactionType.debt;
    final description = transaction.description?.trim() ?? '';
    final faded = style.onContainer.withValues(alpha: 0.75);

    return Align(
      alignment: isDebt ? Alignment.centerLeft : Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            minWidth: 140,
          ),
          child: _PressScale(
            builder: (onHighlight) => Material(
              color: style.container,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(28),
                topRight: const Radius.circular(28),
                bottomLeft: Radius.circular(isDebt ? 6 : 28),
                bottomRight: Radius.circular(isDebt ? 28 : 6),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                onHighlightChanged: onHighlight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: amount,
                          children: [
                            TextSpan(
                              text: ' $unit',
                              style: text.titleSmall?.copyWith(color: faded),
                            ),
                          ],
                        ),
                        style: text.headlineSmallEmphasized?.copyWith(
                          color: style.onContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (description.isNotEmpty)
                        Text(
                          description,
                          style: text.bodyLarge?.copyWith(
                            color: style.onContainer,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(style.icon, size: 14, color: faded),
                          const SizedBox(width: 4),
                          Text(
                            '${style.label} · $time',
                            style: text.labelMedium?.copyWith(color: faded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventBubble extends StatelessWidget {
  const _EventBubble({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _TypeStyle.of(context, TransactionType.event);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: _PressScale(
          builder: (onHighlight) => Material(
            color: style.container,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onHighlightChanged: onHighlight,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(style.icon, size: 18, color: style.onContainer),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        text,
                        style: Theme.of(context).textTheme.bodyMediumEmphasized
                            ?.copyWith(color: style.onContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Changes shape with the entry type and spins once for each entry sent.
class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.style,
    required this.sendCount,
    required this.onTap,
  });

  final _TypeStyle style;
  final int sendCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppText.t(context, 'ثبت', 'Add entry'),
      child: _PressScale(
        builder: (onHighlight) => InkResponse(
          onTap: onTap,
          onHighlightChanged: onHighlight,
          radius: 30,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: style.color),
            duration: const Duration(milliseconds: 260),
            builder: (context, color, _) => SpringValue(
              value: sendCount.toDouble(),
              spring: Springs.expressiveSlowSpatial,
              builder: (context, turns, _) => MorphShape(
                shape: style.shape,
                color: color ?? style.color,
                size: 60,
                turns: turns,
                child: Icon(Icons.send, color: style.onColor, size: 24),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.onTap,
    required this.color,
    required this.onColor,
    this.icon,
    this.label,
    this.tooltip,
  });

  final VoidCallback onTap;
  final Color color;
  final Color onColor;
  final IconData? icon;
  final String? label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final chip = _PressScale(
      builder: (onHighlight) => Material(
        color: color,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onHighlightChanged: onHighlight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) Icon(icon, size: 18, color: onColor),
                if (icon != null && label != null) const SizedBox(width: 6),
                if (label != null)
                  Text(
                    label!,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLargeEmphasized?.copyWith(color: onColor),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip, child: chip);
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color onColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _PressScale(
      builder: (onHighlight) => Material(
        color: color,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onHighlightChanged: onHighlight,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Icon(icon, color: onColor),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLargeEmphasized?.copyWith(color: onColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
