import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/app_preferences.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../utils/app_text.dart';
import '../utils/persian_utils.dart';
import '../utils/statement_formatter.dart';
import '../widgets/animated_widgets.dart';
import '../widgets/glass_app_bar.dart';
import 'insights_sheet.dart';
import 'settings_screen.dart';
import 'transaction_chat_screen.dart';

enum _ContactFilter { all, receivable, payable, settled }

enum _ContactSort { recent, highestBalance, name }

class ContactListScreen extends StatefulWidget {
  final AppPreferences preferences;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final Future<void> Function(AppLanguageMode mode)? onLanguageModeChanged;
  final Future<void> Function(Currency currency)? onDefaultCurrencyChanged;
  final Future<void> Function(AppAccentColor color)? onAccentColorChanged;
  final Future<void> Function(bool value)? onUsePersianDigitsChanged;
  final Future<void> Function()? onDatabaseRestored;

  const ContactListScreen({
    super.key,
    this.preferences = const AppPreferences(),
    this.onThemeModeChanged,
    this.onLanguageModeChanged,
    this.onDefaultCurrencyChanged,
    this.onAccentColorChanged,
    this.onUsePersianDigitsChanged,
    this.onDatabaseRestored,
  });

  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Contact> _contacts = [];
  Currency _defaultCurrency = Currency.toman;
  bool _usePersianDigits = false;
  bool _isLoading = true;
  bool _isSearching = false;
  String _searchQuery = '';
  _ContactFilter _filter = _ContactFilter.all;
  _ContactSort _sort = _ContactSort.recent;

  @override
  void initState() {
    super.initState();
    _defaultCurrency = widget.preferences.defaultCurrency;
    _usePersianDigits = widget.preferences.usePersianDigits;
    _refreshContacts();
  }

  @override
  void didUpdateWidget(covariant ContactListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferences.defaultCurrency !=
            widget.preferences.defaultCurrency ||
        oldWidget.preferences.usePersianDigits !=
            widget.preferences.usePersianDigits) {
      setState(() {
        _defaultCurrency = widget.preferences.defaultCurrency;
        _usePersianDigits = widget.preferences.usePersianDigits;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshContacts() async {
    final data = await DatabaseHelper.instance.getAllContacts();
    final currency = await DatabaseHelper.instance.getDefaultCurrency();
    final persianDigits = await DatabaseHelper.instance.getUsePersianDigits();
    if (!mounted) return;
    setState(() {
      _contacts = data;
      _defaultCurrency = currency;
      _usePersianDigits = persianDigits;
      _isLoading = false;
    });
  }

  bool get _faDigits => AppText.isFa(context) && _usePersianDigits;

  String _currencyLabel() {
    return _defaultCurrency == Currency.toman
        ? AppText.t(context, 'تومان', 'Toman')
        : AppText.t(context, 'ریال', 'Rial');
  }

  String _formatAmount(double amount) {
    return PersianUtils.formatAmount(amount, persianDigits: _faDigits);
  }

  Future<void> _toggleCurrency() async {
    HapticFeedback.selectionClick();
    final next =
        _defaultCurrency == Currency.toman ? Currency.rial : Currency.toman;
    setState(() => _defaultCurrency = next);
    if (widget.onDefaultCurrencyChanged != null) {
      await widget.onDefaultCurrencyChanged!(next);
    } else {
      await DatabaseHelper.instance.setDefaultCurrency(next);
    }
  }

  List<Contact> _filteredAndSortedContacts() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _contacts.where((c) {
      if (q.isNotEmpty) {
        final nameMatch = c.name.toLowerCase().contains(q);
        final noteMatch = (c.note ?? '').toLowerCase().contains(q);
        if (!nameMatch && !noteMatch) return false;
      }

      final bal = c.totalBalanceIn(_defaultCurrency);
      return switch (_filter) {
        _ContactFilter.all => true,
        _ContactFilter.receivable => bal > 0,
        _ContactFilter.payable => bal < 0,
        _ContactFilter.settled => bal == 0,
      };
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return switch (_sort) {
        _ContactSort.recent => () {
            final aTime = a.lastActivityAt;
            final bTime = b.lastActivityAt;
            if (aTime != null && bTime != null) {
              return bTime.compareTo(aTime);
            }
            if (aTime != null) return -1;
            if (bTime != null) return 1;
            return b.id.compareTo(a.id);
          }(),
        _ContactSort.highestBalance => b
            .totalBalanceIn(_defaultCurrency)
            .abs()
            .compareTo(a.totalBalanceIn(_defaultCurrency).abs()),
        _ContactSort.name =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      };
    });

    return filtered;
  }

  void _openContactChat(Contact contact) {
    Navigator.push(
      context,
      HesabakRoute(
        isRtl: AppText.isFa(context),
        builder: (context) => TransactionChatScreen(
          contact: contact,
          usePersianDigits: _usePersianDigits,
        ),
      ),
    ).then((_) => _refreshContacts());
  }

  void _openSettings() {
    Navigator.push(
      context,
      HesabakRoute(
        isRtl: AppText.isFa(context),
        builder: (context) => SettingsScreen(
          initialPreferences: widget.preferences.copyWith(
            defaultCurrency: _defaultCurrency,
            usePersianDigits: _usePersianDigits,
          ),
          onThemeModeChanged: widget.onThemeModeChanged,
          onLanguageModeChanged: widget.onLanguageModeChanged,
          onDefaultCurrencyChanged: widget.onDefaultCurrencyChanged,
          onAccentColorChanged: widget.onAccentColorChanged,
          onUsePersianDigitsChanged: widget.onUsePersianDigitsChanged,
          onDatabaseRestored: () async {
            await widget.onDatabaseRestored?.call();
            await _refreshContacts();
          },
        ),
      ),
    ).then((_) => _refreshContacts());
  }

  void _openInsights() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => InsightsSheet(
        contacts: _contacts,
        currency: _defaultCurrency,
        usePersianDigits: _usePersianDigits,
        onContactSelected: _openContactChat,
      ),
    );
  }

  void _showContactEditor({Contact? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final noteController = TextEditingController(text: existing?.note ?? '');
    bool showNoteField = existing != null && (existing.note ?? '').isNotEmpty;
    int selectedColorIndex = existing?.colorIndex ??
        (_contacts.length % HesabakPalette.avatarGradients.length);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final palette = HesabakPalette.of(dialogContext);
        return Directionality(
          textDirection: AppText.direction(context),
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Row(
                  children: [
                    ContactAvatar(
                      contactId: existing?.id ?? 'preview',
                      initials: nameController.text.trim().isEmpty
                          ? '?'
                          : Contact(
                              id: 'preview',
                              name: nameController.text,
                              transactions: const [],
                            ).avatarInitials,
                      colorIndex: selectedColorIndex,
                      size: 42,
                      enableHero: false,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        existing == null
                            ? AppText.t(
                                context,
                                'افزودن مخاطب جدید',
                                'Add New Contact',
                              )
                            : AppText.t(
                                context,
                                'ویرایش مخاطب',
                                'Edit Contact',
                              ),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          hintText: AppText.t(
                            context,
                            'نام مخاطب',
                            'Contact name',
                          ),
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (showNoteField) ...[
                        TextField(
                          controller: noteController,
                          decoration: InputDecoration(
                            hintText: AppText.t(
                              context,
                              'یادداشت اختیاری (مثلاً همکار، هم‌اتاقی...)',
                              'Optional note (e.g. roommate, friend...)',
                            ),
                            prefixIcon: const Icon(Icons.notes_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ] else ...[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () =>
                                setDialogState(() => showNoteField = true),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              AppText.t(
                                context,
                                'افزودن یادداشت اختیاری',
                                'Add optional note',
                              ),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        AppText.t(context, 'رنگ آواتار', 'Avatar Color'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: List.generate(
                          HesabakPalette.avatarGradients.length,
                          (i) {
                            final colors = HesabakPalette.avatarGradients[i];
                            final selected = selectedColorIndex == i;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setDialogState(() => selectedColorIndex = i);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(colors: colors),
                                  border: Border.all(
                                    color: selected
                                        ? palette.textPrimary
                                        : Colors.transparent,
                                    width: 2.2,
                                  ),
                                  boxShadow: selected
                                      ? [
                                          BoxShadow(
                                            color:
                                                colors.first.withValues(alpha: 0.4),
                                            blurRadius: 8,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(AppText.t(context, 'انصراف', 'Cancel')),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      final trimmedName = nameController.text.trim();
                      if (trimmedName.isEmpty) return;
                      final trimmedNote = noteController.text.trim();
                      if (existing == null) {
                        final newContact = Contact(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          name: trimmedName,
                          transactions: [],
                          note: trimmedNote.isEmpty ? null : trimmedNote,
                          colorIndex: selectedColorIndex,
                        );
                        await DatabaseHelper.instance.insertContact(newContact);
                      } else {
                        final updated = existing.copyWith(
                          name: trimmedName,
                          note: trimmedNote.isEmpty ? null : trimmedNote,
                          clearNote: trimmedNote.isEmpty,
                          colorIndex: selectedColorIndex,
                        );
                        await DatabaseHelper.instance.updateContact(updated);
                      }
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                      HapticFeedback.mediumImpact();
                      _refreshContacts();
                    },
                    child: Text(AppText.t(context, 'تایید', 'Confirm')),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _showContactActions(Contact contact) {
    final palette = HesabakPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => Directionality(
        textDirection: AppText.direction(context),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.hairline.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    ContactAvatar(
                      contactId: contact.id,
                      initials: contact.avatarInitials,
                      colorIndex: contact.colorIndex,
                      size: 44,
                      isPinned: contact.isPinned,
                      enableHero: false,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contact.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (contact.note != null &&
                              contact.note!.trim().isNotEmpty)
                            Text(
                              contact.note!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SheetActionItem(
                  icon: contact.isPinned
                      ? Icons.push_pin_outlined
                      : Icons.push_pin_rounded,
                  color: const Color(0xFFF59E0B),
                  label: contact.isPinned
                      ? AppText.t(context, 'برداشتن سنجاق', 'Unpin Contact')
                      : AppText.t(context, 'سنجاق به بالا', 'Pin to Top'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await DatabaseHelper.instance
                        .setContactPinned(contact.id, !contact.isPinned);
                    _refreshContacts();
                  },
                ),
                _SheetActionItem(
                  icon: Icons.edit_rounded,
                  color: palette.accent,
                  label: AppText.t(context, 'ویرایش مخاطب', 'Edit Contact'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showContactEditor(existing: contact);
                  },
                ),
                _SheetActionItem(
                  icon: Icons.copy_all_rounded,
                  color: palette.event,
                  label: AppText.t(
                    context,
                    'کپی خلاصه حساب',
                    'Copy Account Statement',
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final statement = StatementFormatter.formatContactStatement(
                      contact: contact,
                      currency: _defaultCurrency,
                      isFa: AppText.isFa(context),
                      persianDigits: _usePersianDigits,
                    );
                    await Clipboard.setData(ClipboardData(text: statement));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppText.t(
                            context,
                            'گزارش حساب کپی شد',
                            'Account statement copied',
                          ),
                        ),
                      ),
                    );
                  },
                ),
                _SheetActionItem(
                  icon: Icons.delete_outline_rounded,
                  color: palette.debt,
                  label: AppText.t(context, 'حذف مخاطب', 'Delete Contact'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmDeleteContact(contact);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDeleteContact(Contact contact) {
    final palette = HesabakPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
          title: Text(AppText.t(context, 'حذف مخاطب', 'Delete Contact')),
          content: Text(
            AppText.t(
              context,
              'آیا از حذف "${contact.name}" و تمامی تراکنش‌های آن مطمئن هستید؟',
              'Are you sure you want to delete "${contact.name}" and all transactions?',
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
                await DatabaseHelper.instance.deleteContact(contact.id);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                _refreshContacts();
              },
              child: Text(AppText.t(context, 'حذف', 'Delete')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final isFa = AppText.isFa(context);

    double totalReceivable = 0;
    double totalPayable = 0;
    int receivableCount = 0;
    int payableCount = 0;
    int settledCount = 0;

    for (final c in _contacts) {
      final b = c.totalBalanceIn(_defaultCurrency);
      if (b > 0) {
        totalReceivable += b;
        receivableCount++;
      } else if (b < 0) {
        totalPayable += b.abs();
        payableCount++;
      } else {
        settledCount++;
      }
    }

    final netBalance = totalReceivable - totalPayable;
    final visibleContacts = _filteredAndSortedContacts();

    return Directionality(
      textDirection: AppText.direction(context),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          leadingWidth: 56,
          leading: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14),
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.hairline),
                ),
                child: Image.asset('assets/app_icon.png'),
              ),
            ),
          ),
          title: Text(AppText.t(context, 'حسابک', 'Hesabak')),
          centerTitle: false,
          actions: [
            IconButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
              icon: Icon(
                _isSearching ? Icons.close_rounded : Icons.search_rounded,
              ),
              tooltip: AppText.t(context, 'جستجو', 'Search'),
            ),
            IconButton(
              onPressed: _openInsights,
              icon: const Icon(Icons.insights_rounded),
              tooltip: AppText.t(context, 'آمار مالی', 'Insights'),
            ),
            IconButton(
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_rounded),
              tooltip: AppText.t(context, 'تنظیمات', 'Settings'),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: AmbientCanvas(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: RefreshIndicator(
                      onRefresh: _refreshContacts,
                      edgeOffset:
                          MediaQuery.of(context).padding.top + kToolbarHeight,
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: MediaQuery.of(context).padding.top +
                                  kToolbarHeight +
                                  16,
                            ),
                          ),
                          // Animated collapsible search bar
                          SliverToBoxAdapter(
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              child: _isSearching
                                  ? Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        14,
                                      ),
                                      child: TextField(
                                        controller: _searchController,
                                        autofocus: true,
                                        onChanged: (v) =>
                                            setState(() => _searchQuery = v),
                                        decoration: InputDecoration(
                                          hintText: AppText.t(
                                            context,
                                            'جستجوی مخاطب یا یادداشت...',
                                            'Search contact or note...',
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.search_rounded,
                                            size: 20,
                                          ),
                                          suffixIcon: _searchQuery.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(
                                                    Icons.cancel_rounded,
                                                    size: 18,
                                                  ),
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    setState(
                                                      () => _searchQuery = '',
                                                    );
                                                  },
                                                )
                                              : null,
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                          // Sculptural 2027 Hero Net Balance Dashboard Card
                          SliverToBoxAdapter(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: StaggeredEntrance(
                                index: 0,
                                child: _HeroSummaryCard(
                                  netBalance: netBalance,
                                  totalReceivable: totalReceivable,
                                  totalPayable: totalPayable,
                                  currencyLabel: _currencyLabel(),
                                  persianDigits: _faDigits,
                                  onToggleCurrency: _toggleCurrency,
                                  onTapInsights: _openInsights,
                                ),
                              ),
                            ),
                          ),
                          // Filter pills + Sort selector
                          if (_contacts.isNotEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        physics: const BouncingScrollPhysics(),
                                        child: Row(
                                          children: [
                                            _FilterPill(
                                              label: AppText.t(
                                                context,
                                                'همه',
                                                'All',
                                              ),
                                              count: _contacts.length,
                                              selected:
                                                  _filter == _ContactFilter.all,
                                              color: palette.accent,
                                              persianDigits: _faDigits,
                                              onTap: () => setState(
                                                () => _filter =
                                                    _ContactFilter.all,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _FilterPill(
                                              label: AppText.t(
                                                context,
                                                'طلب',
                                                'Owed',
                                              ),
                                              count: receivableCount,
                                              selected: _filter ==
                                                  _ContactFilter.receivable,
                                              color: palette.credit,
                                              persianDigits: _faDigits,
                                              onTap: () => setState(
                                                () => _filter =
                                                    _ContactFilter.receivable,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _FilterPill(
                                              label: AppText.t(
                                                context,
                                                'بدهی',
                                                'Owing',
                                              ),
                                              count: payableCount,
                                              selected: _filter ==
                                                  _ContactFilter.payable,
                                              color: palette.debt,
                                              persianDigits: _faDigits,
                                              onTap: () => setState(
                                                () => _filter =
                                                    _ContactFilter.payable,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _FilterPill(
                                              label: AppText.t(
                                                context,
                                                'تسویه',
                                                'Settled',
                                              ),
                                              count: settledCount,
                                              selected: _filter ==
                                                  _ContactFilter.settled,
                                              color: palette.textSecondary,
                                              persianDigits: _faDigits,
                                              onTap: () => setState(
                                                () => _filter =
                                                    _ContactFilter.settled,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    PopupMenuButton<_ContactSort>(
                                      initialValue: _sort,
                                      onSelected: (value) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _sort = value);
                                      },
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: _ContactSort.recent,
                                          child: Text(
                                            AppText.t(
                                              context,
                                              'آخرین فعالیت',
                                              'Recent Activity',
                                            ),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: _ContactSort.highestBalance,
                                          child: Text(
                                            AppText.t(
                                              context,
                                              'بیشترین مبلغ',
                                              'Highest Balance',
                                            ),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: _ContactSort.name,
                                          child: Text(
                                            AppText.t(
                                              context,
                                              'حروف الفبا',
                                              'Alphabetical',
                                            ),
                                          ),
                                        ),
                                      ],
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.surface,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: palette.hairline,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.sort_rounded,
                                          size: 18,
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          // Contact cards or empty state
                          if (_contacts.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: EmptyStateView(
                                icon: Icons.account_balance_wallet_rounded,
                                title: AppText.t(
                                  context,
                                  'هنوز مخاطبی اضافه نشده است',
                                  'No contacts yet',
                                ),
                                subtitle: AppText.t(
                                  context,
                                  'اولین دوست یا همکار خود را اضافه کنید تا حساب‌کتاب‌ها را مثل یک چت ساده مدیریت کنید.',
                                  'Add your first friend or colleague to track shared expenses and balances effortlessly.',
                                ),
                                actionLabel: AppText.t(
                                  context,
                                  'افزودن مخاطب',
                                  'Add Contact',
                                ),
                                onAction: () => _showContactEditor(),
                              ),
                            )
                          else if (visibleContacts.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: EmptyStateView(
                                icon: Icons.search_off_rounded,
                                title: AppText.t(
                                  context,
                                  'مخاطبی با این فیلتر پیدا نشد',
                                  'No matching contacts',
                                ),
                                subtitle: AppText.t(
                                  context,
                                  'فیلتر یا عبارت جستجو را تغییر دهید.',
                                  'Try adjusting your search or filter.',
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                16,
                                4,
                                16,
                                MediaQuery.of(context).padding.bottom + 96,
                              ),
                              sliver: SliverList.builder(
                                itemCount: visibleContacts.length,
                                itemBuilder: (context, index) {
                                  final contact = visibleContacts[index];
                                  return StaggeredEntrance(
                                    key: ValueKey('entry_${contact.id}'),
                                    index: index,
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: _ContactLedgerCard(
                                        contact: contact,
                                        currency: _defaultCurrency,
                                        currencyLabel: _currencyLabel(),
                                        isFa: isFa,
                                        persianDigits: _faDigits,
                                        formatAmount: _formatAmount,
                                        onTap: () => _openContactChat(contact),
                                        onLongPress: () =>
                                            _showContactActions(contact),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        floatingActionButton: BouncyTap(
          onTap: () => _showContactEditor(),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.accent, palette.accentSecondary],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.accent.withValues(alpha: 0.36),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person_add, color: Colors.white, size: 21),
                const SizedBox(width: 10),
                Text(
                  AppText.t(context, 'مخاطب جدید', 'New Contact'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroSummaryCard extends StatelessWidget {
  final double netBalance;
  final double totalReceivable;
  final double totalPayable;
  final String currencyLabel;
  final bool persianDigits;
  final VoidCallback onToggleCurrency;
  final VoidCallback onTapInsights;

  const _HeroSummaryCard({
    required this.netBalance,
    required this.totalReceivable,
    required this.totalPayable,
    required this.currencyLabel,
    required this.persianDigits,
    required this.onToggleCurrency,
    required this.onTapInsights,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final statusText = netBalance == 0
        ? AppText.t(context, 'تسویه کامل', 'All Settled')
        : (netBalance > 0
            ? AppText.t(context, 'طلب خالص', 'Net Receivable')
            : AppText.t(context, 'بدهی خالص', 'Net Payable'));
    final statusBadgeColor = netBalance == 0
        ? Colors.white.withValues(alpha: 0.16)
        : (netBalance > 0
            ? const Color(0xFF10B981).withValues(alpha: 0.25)
            : const Color(0xFFFB7185).withValues(alpha: 0.25));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.heroGradient,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroGradient.last.withValues(alpha: 0.34),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle glass specular highlight
          Positioned(
            top: -50,
            right: -30,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.14),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusBadgeColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            netBalance == 0
                                ? Icons.verified_rounded
                                : (netBalance > 0
                                    ? Icons.trending_up_rounded
                                    : Icons.trending_down_rounded),
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    BouncyTap(
                      onTap: onToggleCurrency,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              currencyLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.swap_horiz_rounded,
                              size: 15,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: onTapInsights,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: AnimatedBalanceText(
                          amount: netBalance.abs(),
                          prefix: netBalance > 0
                              ? '+'
                              : (netBalance < 0 ? '-' : ''),
                          persianDigits: persianDigits,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        currencyLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FluidBalanceBar(
                  credit: totalReceivable,
                  debt: totalPayable,
                  height: 7,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStatPill(
                        label: AppText.t(context, 'مجموع طلب', 'Receivable'),
                        amount: totalReceivable,
                        unit: currencyLabel,
                        icon: Icons.south_west_rounded,
                        accentColor: const Color(0xFF34D399),
                        persianDigits: persianDigits,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HeroStatPill(
                        label: AppText.t(context, 'مجموع بدهی', 'Payable'),
                        amount: totalPayable,
                        unit: currencyLabel,
                        icon: Icons.north_east_rounded,
                        accentColor: const Color(0xFFFB7185),
                        persianDigits: persianDigits,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  final String label;
  final double amount;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final bool persianDigits;

  const _HeroStatPill({
    required this.label,
    required this.amount,
    required this.unit,
    required this.icon,
    required this.accentColor,
    required this.persianDigits,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                AnimatedBalanceText(
                  amount: amount,
                  persianDigits: persianDigits,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final Color color;
  final bool persianDigits;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.persianDigits,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final countText = persianDigits
        ? PersianUtils.toPersianDigits(count.toString())
        : count.toString();

    return BouncyTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: isDark ? 0.22 : 0.14)
              : palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.55)
                : palette.hairline,
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? color : palette.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: selected
                    ? color.withValues(alpha: 0.2)
                    : palette.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                countText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? color : palette.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactLedgerCard extends StatelessWidget {
  final Contact contact;
  final Currency currency;
  final String currencyLabel;
  final bool isFa;
  final bool persianDigits;
  final String Function(double) formatAmount;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ContactLedgerCard({
    required this.contact,
    required this.currency,
    required this.currencyLabel,
    required this.isFa,
    required this.persianDigits,
    required this.formatAmount,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final balance = contact.totalBalanceIn(currency);
    final lastTx = contact.lastTransaction;

    final Color badgeBg;
    final Color badgeBorder;
    final Color badgeText;
    final String statusLabel;

    if (balance > 0) {
      badgeBg = palette.creditSoft;
      badgeBorder = palette.creditBorder;
      badgeText = palette.credit;
      statusLabel = AppText.t(context, 'طلب شما', 'You are owed');
    } else if (balance < 0) {
      badgeBg = palette.debtSoft;
      badgeBorder = palette.debtBorder;
      badgeText = palette.debt;
      statusLabel = AppText.t(context, 'بدهی شما', 'You owe');
    } else {
      badgeBg = palette.surfaceElevated;
      badgeBorder = palette.hairline;
      badgeText = palette.textSecondary;
      statusLabel = AppText.t(context, 'تسویه', 'Settled');
    }

    String subtitleText;
    if (lastTx != null) {
      if (lastTx.type == TransactionType.event) {
        subtitleText = '📌 ${lastTx.description ?? ''}';
      } else if (lastTx.description != null &&
          lastTx.description!.trim().isNotEmpty) {
        subtitleText = lastTx.description!.trim();
      } else {
        subtitleText = lastTx.type == TransactionType.credit
            ? AppText.t(context, 'آخرین تراکنش: بستانکاری', 'Last: Credit')
            : AppText.t(context, 'آخرین تراکنش: بدهکاری', 'Last: Debt');
      }
    } else if (contact.note != null && contact.note!.trim().isNotEmpty) {
      subtitleText = contact.note!.trim();
    } else {
      subtitleText = AppText.t(context, 'بدون تراکنش', 'No entries yet');
    }

    final timeLabel = lastTx == null
        ? null
        : PersianUtils.formatRelativeTime(
            lastTx.dateTime,
            isFa: isFa,
            persianDigits: persianDigits,
          );

    return BouncyTap(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            ContactAvatar(
              contactId: contact.id,
              initials: contact.avatarInitials,
              colorIndex: contact.colorIndex,
              size: 50,
              isPinned: contact.isPinned,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          contact.name,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (timeLabel != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          timeLabel,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subtitleText,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: badgeBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeText.withValues(alpha: 0.85),
                    ),
                  ),
                  if (balance != 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${formatAmount(balance.abs())} $currencyLabel',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: badgeText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _SheetActionItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: BouncyTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.hairline),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: color == palette.debt ? color : palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
