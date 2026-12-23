import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../utils/app_text.dart';
import '../utils/currency_formatter.dart';
import '../utils/persian_utils.dart';
import '../utils/statement_formatter.dart';
import '../widgets/animated_widgets.dart';
import '../widgets/glass_app_bar.dart';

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
    final String text =
        PersianUtils.toEnglishDigits(_amountController.text).replaceAll(',', '');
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
    final raw =
        PersianUtils.toEnglishDigits(_amountController.text).replaceAll(',', '');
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
      final String text = PersianUtils.toEnglishDigits(_amountController.text)
          .replaceAll(',', '');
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

    await DatabaseHelper.instance
        .insertTransaction(newTransaction, widget.contact.id);
    if (!mounted) return;

    HapticFeedback.mediumImpact();
    setState(() {
      widget.contact.transactions.add(newTransaction!);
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
    FocusScope.of(context).unfocus();
  }

  Future<void> _quickSettle() async {
    final balanceRial = widget.contact.totalBalanceIn(Currency.rial);
    if (balanceRial == 0) return;

    final balanceDefault = widget.contact.totalBalanceIn(_defaultCurrency);
    final settleType =
        balanceRial > 0 ? TransactionType.debt : TransactionType.credit;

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
            ElevatedButton(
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
      _celebrationCount++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppText.t(
            context,
            'حساب با ${widget.contact.name} تسویه شد!',
            'Settled up with ${widget.contact.name}!',
          ),
        ),
      ),
    );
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

  void _showTransactionSheet(FinancialTransaction transaction) {
    HapticFeedback.selectionClick();
    final palette = HesabakPalette.of(context);
    final isFa = AppText.isFa(context);
    final state = _computeStateUpTo(transaction);
    final isEvent = transaction.type == TransactionType.event;
    final isDebt = transaction.type == TransactionType.debt;

    final typeColor = isEvent
        ? palette.event
        : (isDebt ? palette.debt : palette.credit);
    final typeTitle = isEvent
        ? AppText.t(context, 'رویداد', 'Event')
        : (isDebt
            ? AppText.t(context, 'بدهکاری', 'Debt')
            : AppText.t(context, 'بستانکاری', 'Credit'));

    final dateLabel = isFa
        ? JalaliDate.fromDateTime(transaction.dateTime)
            .formatLong(persianDigits: _faDigits)
        : '${JalaliDate.monthNamesEnShort[transaction.dateTime.month - 1]} ${transaction.dateTime.day}, ${transaction.dateTime.year}';
    final timeLabel =
        PersianUtils.formatTime(transaction.dateTime, persianDigits: _faDigits);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Directionality(
        textDirection: AppText.direction(context),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.hairline.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: typeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        typeTitle,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: typeColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$dateLabel • $timeLabel',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!isEvent) ...[
                  Text(
                    '${_formatAmount(transaction.amountInCurrency(_defaultCurrency))} ${_currencyLabel()}',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: typeColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_formatAmount(transaction.amountInCurrency(_defaultCurrency == Currency.toman ? Currency.rial : Currency.toman))} ${_currencyLabel(_defaultCurrency == Currency.toman ? Currency.rial : Currency.toman)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (transaction.description != null &&
                    transaction.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    transaction.description!,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Live cumulative state up to this point
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.bar_chart_rounded,
                            size: 16,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppText.t(
                              context,
                              'وضعیت حساب تا این تراکنش',
                              'Running Balance Up To Here',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StateStat(
                              label: AppText.t(context, 'بستانکاری', 'Credit'),
                              value:
                                  '${_formatAmount(state.credit)} ${_currencyLabel()}',
                              color: palette.credit,
                            ),
                          ),
                          Expanded(
                            child: _StateStat(
                              label: AppText.t(context, 'بدهکاری', 'Debt'),
                              value:
                                  '${_formatAmount(state.debt)} ${_currencyLabel()}',
                              color: palette.debt,
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 18, color: palette.hairline),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            state.net == 0
                                ? AppText.t(context, 'تراز', 'Net Balance')
                                : (state.net > 0
                                    ? AppText.t(context, 'طلب شما', 'You are owed')
                                    : AppText.t(context, 'بدهی شما', 'You owe')),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            state.net == 0
                                ? AppText.t(context, 'تسویه', 'Settled')
                                : '${_formatAmount(state.net.abs())} ${_currencyLabel()}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: state.net == 0
                                  ? palette.textSecondary
                                  : (state.net > 0
                                      ? palette.credit
                                      : palette.debt),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _SheetMiniButton(
                        icon: Icons.edit_rounded,
                        label: AppText.t(context, 'ویرایش', 'Edit'),
                        color: palette.accent,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _editTransaction(transaction);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SheetMiniButton(
                        icon: Icons.copy_rounded,
                        label: AppText.t(context, 'تکرار', 'Duplicate'),
                        color: palette.event,
                        onTap: () async {
                          Navigator.pop(sheetContext);
                          final dup = transaction.copyWith(
                            id: DateTime.now().millisecondsSinceEpoch.toString(),
                            dateTime: DateTime.now(),
                          );
                          await DatabaseHelper.instance
                              .insertTransaction(dup, widget.contact.id);
                          if (!mounted) return;
                          HapticFeedback.mediumImpact();
                          setState(() => widget.contact.transactions.add(dup));
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) => _scrollToBottom());
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SheetMiniButton(
                        icon: Icons.delete_outline_rounded,
                        label: AppText.t(context, 'حذف', 'Delete'),
                        color: palette.debt,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _deleteTransaction(transaction);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _deleteTransaction(FinancialTransaction transaction) {
    final palette = HesabakPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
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
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.debt,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await DatabaseHelper.instance.deleteTransaction(transaction.id);
                if (!mounted) return;
                setState(() {
                  widget.contact.transactions
                      .removeWhere((t) => t.id == transaction.id);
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

    final palette = HesabakPalette.of(context);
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
      final raw = PersianUtils.toEnglishDigits(amountController.text)
          .replaceAll(',', '');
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
              title: Text(AppText.t(context, 'ویرایش تراکنش', 'Edit Transaction')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSegmentedControl<TransactionType>(
                      selected: editType,
                      onChanged: (v) => setDialogState(() => editType = v),
                      height: 40,
                      options: [
                        SegmentOption(
                          value: TransactionType.debt,
                          label: AppText.t(context, 'بدهکار', 'Debt'),
                          activeColor: palette.debt,
                        ),
                        SegmentOption(
                          value: TransactionType.credit,
                          label: AppText.t(context, 'بستانکار', 'Credit'),
                          activeColor: palette.credit,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (amountInWords.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          amountInWords,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.accent,
                            fontWeight: FontWeight.w700,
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
                          child: Text(
                            _currencyLabel(editCurrency),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                            ),
                          ),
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
                    BouncyTap(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: editDate,
                          firstDate: DateTime(2015),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                              color: palette.accent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              PersianUtils.formatCompactDate(
                                editDate,
                                isFa: AppText.isFa(context),
                                persianDigits: _faDigits,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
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
                ElevatedButton(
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

    final String raw = PersianUtils.toEnglishDigits(amountController.text)
        .replaceAll(',', '');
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

    final convertedAmount =
        convertCurrencyAmount(enteredAmount, editCurrency, Currency.rial);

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
      final index =
          widget.contact.transactions.indexWhere((t) => t.id == transaction.id);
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
            ElevatedButton(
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
      final index =
          widget.contact.transactions.indexWhere((t) => t.id == transaction.id);
      if (index != -1) {
        widget.contact.transactions[index] = updated;
      }
    });
  }

  List<dynamic> _getGroupedItems() {
    final List<dynamic> items = [];
    String? previousDate;
    final q = _searchQuery.trim().toLowerCase();

    final filtered = widget.contact.transactions.where((t) {
      if (_typeFilter != null && t.type != _typeFilter) return false;
      if (q.isNotEmpty) {
        final descMatch = (t.description ?? '').toLowerCase().contains(q);
        final amtMatch = t.type != TransactionType.event &&
            _formatAmount(t.amountInCurrency(_defaultCurrency))
                .toLowerCase()
                .contains(q);
        if (!descMatch && !amtMatch) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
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
    final palette = HesabakPalette.of(context);
    if (_isSettingsLoading) {
      return Directionality(
        textDirection: AppText.direction(context),
        child: const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final groupedItems = _getGroupedItems();
    final balance = widget.contact.totalBalanceIn(_defaultCurrency);
    final balanceColor = balance == 0
        ? palette.textSecondary
        : (balance > 0 ? palette.credit : palette.debt);

    return Directionality(
      textDirection: AppText.direction(context),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          title: Row(
            children: [
              ContactAvatar(
                contactId: widget.contact.id,
                initials: widget.contact.avatarInitials,
                colorIndex: widget.contact.colorIndex,
                size: 38,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.contact.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    balance == 0
                        ? Text(
                            AppText.t(context, 'تسویه', 'Settled'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: balanceColor,
                            ),
                          )
                        : AnimatedBalanceText(
                            amount: balance.abs(),
                            prefix: balance > 0
                                ? '${AppText.t(context, 'طلب شما', 'You are owed')}: '
                                : '${AppText.t(context, 'بدهی شما', 'You owe')}: ',
                            suffix: _currencyLabel(),
                            persianDigits: _faDigits,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: balanceColor,
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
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
              icon: Icon(
                _isSearching ? Icons.close_rounded : Icons.search_rounded,
              ),
              tooltip: AppText.t(context, 'جستجو', 'Search'),
            ),
            IconButton(
              onPressed: _copyStatement,
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              tooltip: AppText.t(context, 'کپی گزارش', 'Copy Statement'),
            ),
          ],
        ),
        body: AmbientCanvas(
          topTint: balance == 0
              ? palette.accent
              : (balance > 0 ? palette.credit : palette.debt),
          child: Stack(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).padding.top +
                            kToolbarHeight +
                            4,
                      ),
                      // Search & filter bar
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: _isSearching
                            ? Container(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 10, 16, 10),
                                decoration: BoxDecoration(
                                  color: palette.surface.withValues(alpha: 0.9),
                                  border: Border(
                                    bottom: BorderSide(color: palette.hairline),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    TextField(
                                      controller: _searchController,
                                      autofocus: true,
                                      onChanged: (v) =>
                                          setState(() => _searchQuery = v),
                                      decoration: InputDecoration(
                                        hintText: AppText.t(
                                          context,
                                          'جستجو در توضیحات یا مبلغ...',
                                          'Search descriptions or amounts...',
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          size: 19,
                                        ),
                                        isDense: true,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          _ChatFilterChip(
                                            label:
                                                AppText.t(context, 'همه', 'All'),
                                            selected: _typeFilter == null,
                                            color: palette.accent,
                                            onTap: () => setState(
                                              () => _typeFilter = null,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          _ChatFilterChip(
                                            label: AppText.t(
                                              context,
                                              'بدهکار',
                                              'Debt',
                                            ),
                                            selected: _typeFilter ==
                                                TransactionType.debt,
                                            color: palette.debt,
                                            onTap: () => setState(
                                              () => _typeFilter =
                                                  TransactionType.debt,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          _ChatFilterChip(
                                            label: AppText.t(
                                              context,
                                              'بستانکار',
                                              'Credit',
                                            ),
                                            selected: _typeFilter ==
                                                TransactionType.credit,
                                            color: palette.credit,
                                            onTap: () => setState(
                                              () => _typeFilter =
                                                  TransactionType.credit,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          _ChatFilterChip(
                                            label: AppText.t(
                                              context,
                                              'رویداد',
                                              'Event',
                                            ),
                                            selected: _typeFilter ==
                                                TransactionType.event,
                                            color: palette.event,
                                            onTap: () => setState(
                                              () => _typeFilter =
                                                  TransactionType.event,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      // Smart Quick Settle strip
                      AnimatedSize(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: balance != 0
                            ? Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 10, 16, 2),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: balance > 0
                                        ? palette.creditSoft
                                        : palette.debtSoft,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: balance > 0
                                          ? palette.creditBorder
                                          : palette.debtBorder,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        balance > 0
                                            ? Icons.south_west_rounded
                                            : Icons.north_east_rounded,
                                        color: balanceColor,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          balance > 0
                                              ? AppText.t(
                                                  context,
                                                  '${widget.contact.name} به شما بدهکار است',
                                                  '${widget.contact.name} owes you',
                                                )
                                              : AppText.t(
                                                  context,
                                                  'شما به ${widget.contact.name} بدهکارید',
                                                  'You owe ${widget.contact.name}',
                                                ),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: balanceColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      BouncyTap(
                                        onTap: _quickSettle,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: balanceColor,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.done_all_rounded,
                                                color: Colors.white,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                AppText.t(
                                                  context,
                                                  'تسویه سریع',
                                                  'Settle',
                                                ),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      // Messages timeline
                      Expanded(
                        child: widget.contact.transactions.isEmpty
                            ? EmptyStateView(
                                icon: Icons.chat_bubble_outline_rounded,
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
                              )
                            : groupedItems.isEmpty
                                ? EmptyStateView(
                                    icon: Icons.filter_list_off_rounded,
                                    title: AppText.t(
                                      context,
                                      'نتیجه‌ای یافت نشد',
                                      'No matching entries',
                                    ),
                                    subtitle: AppText.t(
                                      context,
                                      'فیلتر یا متن جستجو را تغییر دهید.',
                                      'Try a different search query or filter.',
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _messagesScrollController,
                                    reverse: true,
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      14,
                                    ),
                                    itemCount: groupedItems.length,
                                    itemBuilder: (context, index) {
                                      final item = groupedItems[index];

                                      if (item is String) {
                                        return Center(
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: palette.surface,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: palette.hairline,
                                              ),
                                            ),
                                            child: Text(
                                              item,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ),
                                        );
                                      }

                                      final t = item as FinancialTransaction;

                                      if (t.type == TransactionType.event) {
                                        return Center(
                                          child: BouncyTap(
                                            onTap: () =>
                                                _showTransactionSheet(t),
                                            child: Container(
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                vertical: 6,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: palette.eventSoft,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                border: Border.all(
                                                  color: palette.eventBorder,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.auto_awesome_rounded,
                                                    size: 14,
                                                    color: palette.event,
                                                  ),
                                                  const SizedBox(width: 7),
                                                  Flexible(
                                                    child: Text(
                                                      t.description ?? '',
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: palette.event,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }

                                      final isDebt =
                                          t.type == TransactionType.debt;
                                      return _TransactionBubble(
                                        transaction: t,
                                        isDebt: isDebt,
                                        formattedAmount:
                                            '${_formatAmount(t.amountInCurrency(_defaultCurrency))} ${_currencyLabel()}',
                                        formattedTime: PersianUtils.formatTime(
                                          t.dateTime,
                                          persianDigits: _faDigits,
                                        ),
                                        onTap: () => _showTransactionSheet(t),
                                      );
                                    },
                                  ),
                      ),
                      _buildComposer(palette),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: CelebrationSparkles(triggerCount: _celebrationCount),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(HesabakPalette palette) {
    final activeColor = switch (_selectedType) {
      TransactionType.debt => palette.debt,
      TransactionType.credit => palette.credit,
      TransactionType.event => palette.event,
    };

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

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            MediaQuery.of(context).padding.bottom + 12,
          ),
          decoration: BoxDecoration(
            color: palette.surfaceGlass,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(
              top: BorderSide(color: palette.hairline),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Animated amount-in-words preview pill
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: (_amountInWords.isNotEmpty &&
                        _selectedType != TransactionType.event)
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: activeColor.withValues(alpha: 0.11),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: activeColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            _amountInWords,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: activeColor,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              // Animated sliding pill selector for Debt / Credit / Event
              AnimatedSegmentedControl<TransactionType>(
                selected: _selectedType,
                height: 40,
                onChanged: (type) {
                  setState(() => _selectedType = type);
                  _updateAmountInWords();
                },
                options: [
                  SegmentOption(
                    value: TransactionType.debt,
                    label: AppText.t(context, 'بدهکار', 'Debt'),
                    icon: Icons.north_east_rounded,
                    activeColor: palette.debt,
                  ),
                  SegmentOption(
                    value: TransactionType.credit,
                    label: AppText.t(context, 'بستانکار', 'Credit'),
                    icon: Icons.south_west_rounded,
                    activeColor: palette.credit,
                  ),
                  SegmentOption(
                    value: TransactionType.event,
                    label: AppText.t(context, 'رویداد', 'Event'),
                    icon: Icons.auto_awesome_rounded,
                    activeColor: palette.event,
                  ),
                ],
              ),
              // Collapsible Amount Row + Quick Amount Chips
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: _selectedType != TransactionType.event
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _amountController,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    CurrencyTextInputFormatter(),
                                  ],
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    hintText: AppText.t(
                                      context,
                                      'مبلغ را وارد کنید...',
                                      'Enter amount...',
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    suffixIcon: Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 6,
                                      ),
                                      child: BouncyTap(
                                        onTap: () {
                                          setState(() {
                                            _selectedCurrency =
                                                _selectedCurrency ==
                                                        Currency.toman
                                                    ? Currency.rial
                                                    : Currency.toman;
                                          });
                                          _updateAmountInWords();
                                        },
                                        child: Container(
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: palette.accent
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          alignment: Alignment.center,
                                          width: 68,
                                          child: Text(
                                            _currencyLabel(_selectedCurrency),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: palette.accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              BouncyTap(
                                onTap: _pickCustomDate,
                                child: Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _customDate != null
                                        ? palette.accent.withValues(alpha: 0.14)
                                        : palette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: _customDate != null
                                          ? palette.accent.withValues(alpha: 0.5)
                                          : palette.hairline,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 16,
                                        color: _customDate != null
                                            ? palette.accent
                                            : palette.textSecondary,
                                      ),
                                      if (_customDate != null) ...[
                                        const SizedBox(width: 5),
                                        Text(
                                          PersianUtils.formatCompactDate(
                                            _customDate!,
                                            isFa: AppText.isFa(context),
                                            persianDigits: _faDigits,
                                          ),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: palette.accent,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 30,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: quickSteps.length +
                                  (_amountController.text.isNotEmpty ? 1 : 0),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 6),
                              itemBuilder: (context, idx) {
                                if (_amountController.text.isNotEmpty &&
                                    idx == 0) {
                                  return BouncyTap(
                                    onTap: () => _amountController.clear(),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.debtSoft,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: palette.debtBorder,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.backspace_outlined,
                                        size: 14,
                                        color: palette.debt,
                                      ),
                                    ),
                                  );
                                }
                                final stepIndex =
                                    _amountController.text.isNotEmpty
                                        ? idx - 1
                                        : idx;
                                final step = quickSteps[stepIndex];
                                return BouncyTap(
                                  onTap: () => _addQuickAmount(step.value),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: palette.hairline,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      step.label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 10),
              // Description input + animated glowing Send button
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _descriptionController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _addTransaction(),
                      decoration: InputDecoration(
                        hintText: _selectedType == TransactionType.event
                            ? AppText.t(
                                context,
                                'متن رویداد را بنویسید...',
                                'Write an event note...',
                              )
                            : AppText.t(
                                context,
                                'توضیحات اختیاری (مثلاً شام، کرایه...)',
                                'Optional note (e.g. dinner, ride...)',
                              ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BouncyTap(
                    onTap: _addTransaction,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.36),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionBubble extends StatelessWidget {
  final FinancialTransaction transaction;
  final bool isDebt;
  final String formattedAmount;
  final String formattedTime;
  final VoidCallback onTap;

  const _TransactionBubble({
    required this.transaction,
    required this.isDebt,
    required this.formattedAmount,
    required this.formattedTime,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final bubbleBg = isDebt ? palette.debtSoft : palette.creditSoft;
    final bubbleBorder = isDebt ? palette.debtBorder : palette.creditBorder;
    final accent = isDebt ? palette.debt : palette.credit;
    final label = isDebt
        ? AppText.t(context, 'بدهکار', 'Debt')
        : AppText.t(context, 'بستانکار', 'Credit');

    return Align(
      alignment: isDebt ? Alignment.centerLeft : Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: BouncyTap(
          onTap: onTap,
          pressedScale: 0.975,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
              minWidth: 132,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
              decoration: BoxDecoration(
                color: bubbleBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isDebt ? 6 : 20),
                  bottomRight: Radius.circular(isDebt ? 20 : 6),
                ),
                border: Border.all(color: bubbleBorder, width: 1.1),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.07),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isDebt
                                  ? Icons.north_east_rounded
                                  : Icons.south_west_rounded,
                              size: 12,
                              color: accent,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formattedAmount,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (transaction.description != null &&
                      transaction.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      transaction.description!,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formattedTime,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ChatFilterChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return BouncyTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.5) : palette.hairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? color : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _StateStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StateStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: HesabakPalette.of(context).textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SheetMiniButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SheetMiniButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 19),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color == palette.debt ? color : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
