import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_preferences.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../utils/app_text.dart';
import '../utils/persian_utils.dart';
import '../utils/statement_formatter.dart';
import '../widgets/balance_visuals.dart';
import '../widgets/button_group.dart';
import '../widgets/segmented_list.dart';
import '../widgets/shapes.dart';
import 'contact_editor_sheet.dart';
import 'insights_screen.dart';
import 'settings_screen.dart';
import 'transaction_chat_screen.dart';

enum _HomeTab { contacts, insights, settings }

enum _ContactFilter { all, receivable, payable, settled }

enum _ContactSort { recent, highestBalance, name }

class ContactListScreen extends StatefulWidget {
  final AppPreferences preferences;

  /// Material You wallpaper color, or null where Android does not provide one.
  final Color? systemAccent;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final Future<void> Function(AppLanguageMode mode)? onLanguageModeChanged;
  final Future<void> Function(Currency currency)? onDefaultCurrencyChanged;
  final Future<void> Function(AppAccentColor color)? onAccentColorChanged;
  final Future<void> Function(bool value)? onUsePersianDigitsChanged;
  final Future<void> Function()? onDatabaseRestored;

  const ContactListScreen({
    super.key,
    this.preferences = const AppPreferences(),
    this.systemAccent,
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
  final ScrollController _scrollController = ScrollController();
  List<Contact> _contacts = [];
  Currency _defaultCurrency = Currency.toman;
  bool _usePersianDigits = false;
  bool _isLoading = true;
  _HomeTab _tab = _HomeTab.contacts;
  bool _fabExtended = true;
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
    _scrollController.dispose();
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
    final next = _defaultCurrency == Currency.toman
        ? Currency.rial
        : Currency.toman;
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
        _ContactSort.highestBalance =>
          b
              .totalBalanceIn(_defaultCurrency)
              .abs()
              .compareTo(a.totalBalanceIn(_defaultCurrency).abs()),
        _ContactSort.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
      };
    });

    return filtered;
  }

  void _openContactChat(Contact contact, Rect source) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      ContainerTransformRoute<void>(
        source: source,
        sourceColor: Theme.of(context).colorScheme.surfaceContainer,
        sourceRadius: ListSegment.outerRadius,
        builder: (context) => TransactionChatScreen(
          contact: contact,
          usePersianDigits: _usePersianDigits,
        ),
      ),
    ).then((_) => _refreshContacts());
  }

  void _selectTab(_HomeTab tab) {
    if (tab == _tab) {
      if (tab == _HomeTab.contacts && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubicEmphasized,
        );
      }
      return;
    }
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = tab;
      _fabExtended = true;
    });
  }

  void _setFilter(_ContactFilter filter) {
    HapticFeedback.selectionClick();
    setState(() => _filter = filter);
  }

  Future<void> _showContactEditor({Contact? existing}) async {
    HapticFeedback.selectionClick();
    final saved = await showContactEditorSheet(
      context,
      existing: existing,
      suggestedStyle: _contacts.length % AvatarStyle.all.length,
    );
    if (!saved) return;
    HapticFeedback.mediumImpact();
    await _refreshContacts();
  }

  void _showContactActions(Contact contact) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        final text = Theme.of(sheetContext).textTheme;
        final ledger = LedgerColors.of(sheetContext);
        final note = contact.note?.trim() ?? '';
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 8),
                    ContactAvatar(
                      contactId: contact.id,
                      initials: contact.avatarInitials,
                      colorIndex: contact.colorIndex,
                      size: 64,
                      isPinned: contact.isPinned,
                      enableHero: false,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(contact.name, style: text.titleLargeEmphasized),
                          if (note.isNotEmpty)
                            Text(
                              note,
                              style: text.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _SheetAction(
                  index: 0,
                  first: true,
                  icon: contact.isPinned
                      ? Icons.push_pin_outlined
                      : Icons.push_pin_rounded,
                  color: scheme.tertiaryContainer,
                  onColor: scheme.onTertiaryContainer,
                  label: contact.isPinned
                      ? AppText.t(context, 'برداشتن سنجاق', 'Unpin Contact')
                      : AppText.t(context, 'سنجاق به بالا', 'Pin to Top'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await DatabaseHelper.instance.setContactPinned(
                      contact.id,
                      !contact.isPinned,
                    );
                    _refreshContacts();
                  },
                ),
                _SheetAction(
                  index: 1,
                  icon: Icons.edit_rounded,
                  color: scheme.primaryContainer,
                  onColor: scheme.onPrimaryContainer,
                  label: AppText.t(context, 'ویرایش مخاطب', 'Edit Contact'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showContactEditor(existing: contact);
                  },
                ),
                _SheetAction(
                  index: 2,
                  icon: Icons.copy_all_rounded,
                  color: scheme.secondaryContainer,
                  onColor: scheme.onSecondaryContainer,
                  label: AppText.t(
                    context,
                    'کپی خلاصه حساب',
                    'Copy Account Statement',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _copyStatement(contact);
                  },
                ),
                _SheetAction(
                  index: 3,
                  last: true,
                  icon: Icons.delete_outline_rounded,
                  color: ledger.debtContainer,
                  onColor: ledger.onDebtContainer,
                  labelColor: ledger.debt,
                  label: AppText.t(context, 'حذف مخاطب', 'Delete Contact'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmDeleteContact(contact);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _copyStatement(Contact contact) async {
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
          AppText.t(context, 'گزارش حساب کپی شد', 'Account statement copied'),
        ),
      ),
    );
  }

  void _confirmDeleteContact(Contact contact) {
    final ledger = LedgerColors.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: ledger.debt),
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
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ledger.debt,
              foregroundColor: ledger.onDebt,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final onContacts = _tab == _HomeTab.contacts;
    return PopScope(
      canPop: onContacts,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _selectTab(_HomeTab.contacts);
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          reverseDuration: const Duration(milliseconds: 140),
          switchInCurve: Curves.easeInOutCubicEmphasized,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(_tab),
            child: switch (_tab) {
              _HomeTab.contacts => _buildContacts(context),
              _HomeTab.insights => InsightsScreen(
                contacts: _contacts,
                currency: _defaultCurrency,
                usePersianDigits: _usePersianDigits,
                onContactSelected: _openContactChat,
              ),
              _HomeTab.settings => SettingsScreen(
                initialPreferences: widget.preferences.copyWith(
                  defaultCurrency: _defaultCurrency,
                  usePersianDigits: _usePersianDigits,
                ),
                systemAccent: widget.systemAccent,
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
            },
          ),
        ),
        floatingActionButton: onContacts && !_isLoading
            ? FloatingActionButton.extended(
                onPressed: () => _showContactEditor(),
                isExtended: _fabExtended,
                tooltip: AppText.t(context, 'مخاطب جدید', 'New Contact'),
                icon: const Icon(Icons.person_add),
                label: Text(AppText.t(context, 'مخاطب جدید', 'New Contact')),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab.index,
          onDestinationSelected: (i) => _selectTab(_HomeTab.values[i]),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.people_alt_outlined),
              selectedIcon: const Icon(Icons.people_alt_rounded),
              label: AppText.t(context, 'حساب‌ها', 'Accounts'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.donut_large_outlined),
              selectedIcon: const Icon(Icons.donut_large_rounded),
              label: AppText.t(context, 'آمار مالی', 'Insights'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: AppText.t(context, 'تنظیمات', 'Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContacts(BuildContext context) {
    if (_isLoading) {
      return const Center(child: LoadingIndicator.contained());
    }
    final text = Theme.of(context).textTheme;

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

    final visible = _filteredAndSortedContacts();
    final pinned = visible.where((c) => c.isPinned).toList();
    final others = visible.where((c) => !c.isPinned).toList();

    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis != Axis.vertical) return false;
        final extended = switch (n.direction) {
          ScrollDirection.reverse => false,
          ScrollDirection.forward => true,
          _ => _fabExtended,
        };
        if (extended != _fabExtended) setState(() => _fabExtended = extended);
        return false;
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: RefreshIndicator(
            onRefresh: _refreshContacts,
            edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
            child: CustomScrollView(
              key: const PageStorageKey('contacts'),
              controller: _scrollController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 100,
                  automaticallyImplyLeading: false,
                  flexibleSpace: FlexibleSpaceBar(
                    centerTitle: false,
                    expandedTitleScale: 1.7,
                    titlePadding: const EdgeInsetsDirectional.only(
                      start: 24,
                      bottom: 12,
                    ),
                    title: Text(
                      AppText.t(context, 'حسابک', 'Hesabak'),
                      style: text.titleLargeEmphasized?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                if (_contacts.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: _BalanceHero(
                        receivable: totalReceivable,
                        payable: totalPayable,
                        currencyLabel: _currencyLabel(),
                        persianDigits: _faDigits,
                        scroll: _scrollController,
                        onToggleCurrency: _toggleCurrency,
                        onOpenInsights: () => _selectTab(_HomeTab.insights),
                        onTapReceivable: () =>
                            _setFilter(_ContactFilter.receivable),
                        onTapPayable: () => _setFilter(_ContactFilter.payable),
                      ),
                    ),
                  ),
                if (_contacts.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 88),
                      child: EmptyState(
                        icon: Icons.group_add_rounded,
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
                      ),
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Entrance(index: 2, child: _buildSearch(context)),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Entrance(
                        index: 3,
                        child: _buildFilters(
                          context,
                          receivableCount,
                          payableCount,
                          settledCount,
                        ),
                      ),
                    ),
                  ),
                  if (visible.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 24, bottom: 96),
                      sliver: SliverToBoxAdapter(
                        child: EmptyState(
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
                      ),
                    )
                  else ...[
                    if (pinned.isNotEmpty) ...[
                      _sectionLabel(AppText.t(context, 'سنجاق‌شده', 'Pinned')),
                      _contactGroup(pinned, 4),
                    ],
                    if (others.isNotEmpty) ...[
                      if (pinned.isNotEmpty)
                        _sectionLabel(AppText.t(context, 'بقیه', 'Everyone'))
                      else
                        const SliverToBoxAdapter(child: SizedBox(height: 20)),
                      _contactGroup(others, 4 + pinned.length),
                    ],
                    const SliverToBoxAdapter(child: SizedBox(height: 104)),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
    sliver: SliverToBoxAdapter(child: Entrance(index: 4, child: SectionLabel(label))),
  );

  Widget _contactGroup(List<Contact> contacts, int entranceOffset) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: contacts.length,
        // Keeps each row's state when sorting or filtering moves it.
        findChildIndexCallback: (key) {
          final id = (key as ValueKey<String>).value;
          final index = contacts.indexWhere((c) => c.id == id);
          return index == -1 ? null : index;
        },
        itemBuilder: (context, index) {
          final contact = contacts[index];
          return Entrance(
            key: ValueKey(contact.id),
            index: index + entranceOffset,
            child: ListSegment(
              first: index == 0,
              last: index == contacts.length - 1,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: (rect) => _openContactChat(contact, rect),
              onLongPress: () => _showContactActions(contact),
              child: _ContactRow(
                contact: contact,
                currency: _defaultCurrency,
                currencyLabel: _currencyLabel(),
                persianDigits: _faDigits,
                formatAmount: _formatAmount,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: AppText.t(
                context,
                'جستجوی مخاطب یا یادداشت...',
                'Search contact or note...',
              ),
              prefixIcon: const Padding(
                padding: EdgeInsetsDirectional.only(start: 18, end: 12),
                child: Icon(Icons.search_rounded),
              ),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: AppText.t(context, 'پاک کردن', 'Clear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        MenuAnchor(
          menuChildren: [
            for (final (sort, label) in [
              (
                _ContactSort.recent,
                AppText.t(context, 'آخرین فعالیت', 'Recent Activity'),
              ),
              (
                _ContactSort.highestBalance,
                AppText.t(context, 'بیشترین مبلغ', 'Highest Balance'),
              ),
              (
                _ContactSort.name,
                AppText.t(context, 'حروف الفبا', 'Alphabetical'),
              ),
            ])
              MenuItemButton(
                leadingIcon: Icon(
                  Icons.check_rounded,
                  color: sort == _sort ? null : Colors.transparent,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _sort = sort);
                },
                child: Text(label),
              ),
          ],
          builder: (context, menu, _) => IconButton.filledTonal(
            style: IconButton.styleFrom(sizeVariant: ButtonSizeVariant.medium),
            tooltip: AppText.t(context, 'مرتب‌سازی', 'Sort'),
            icon: const Icon(Icons.swap_vert_rounded),
            onPressed: () => menu.isOpen ? menu.close() : menu.open(),
          ),
        ),
      ],
    );
  }

  Widget _buildFilters(
    BuildContext context,
    int receivable,
    int payable,
    int settled,
  ) {
    final ledger = LedgerColors.of(context);
    String count(int value) =>
        _faDigits ? PersianUtils.toPersianDigits('$value') : '$value';
    return ConnectedButtonGroup<_ContactFilter>(
      selected: _filter,
      onChanged: (v) => setState(() => _filter = v),
      options: [
        ButtonGroupOption(
          value: _ContactFilter.all,
          label: AppText.t(context, 'همه', 'All'),
          count: count(_contacts.length),
        ),
        ButtonGroupOption(
          value: _ContactFilter.receivable,
          label: AppText.t(context, 'طلب', 'Owed'),
          count: count(receivable),
          color: ledger.credit,
          onColor: ledger.onCredit,
        ),
        ButtonGroupOption(
          value: _ContactFilter.payable,
          label: AppText.t(context, 'بدهی', 'Owing'),
          count: count(payable),
          color: ledger.debt,
          onColor: ledger.onDebt,
        ),
        ButtonGroupOption(
          value: _ContactFilter.settled,
          label: AppText.t(context, 'تسویه', 'Settled'),
          count: count(settled),
        ),
      ],
    );
  }
}

/// Net balance mosaic: one large tile over two connected totals. The shapes
/// turn and the wave travels as the page scrolls.
class _BalanceHero extends StatefulWidget {
  const _BalanceHero({
    required this.receivable,
    required this.payable,
    required this.currencyLabel,
    required this.persianDigits,
    required this.scroll,
    required this.onToggleCurrency,
    required this.onOpenInsights,
    required this.onTapReceivable,
    required this.onTapPayable,
  });

  final double receivable;
  final double payable;
  final String currencyLabel;
  final bool persianDigits;
  final ScrollController scroll;
  final VoidCallback onToggleCurrency;
  final VoidCallback onOpenInsights;
  final VoidCallback onTapReceivable;
  final VoidCallback onTapPayable;

  @override
  State<_BalanceHero> createState() => _BalanceHeroState();
}

class _BalanceHeroState extends State<_BalanceHero> {
  int _currencyTaps = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final net = widget.receivable - widget.payable;
    final on = scheme.onPrimaryContainer;

    final (status, icon, shape) = net == 0
        ? (
            AppText.t(context, 'همه‌چیز تسویه است', 'All settled'),
            Icons.done_all_rounded,
            MaterialShapes.clover8Leaf,
          )
        : net > 0
        ? (
            AppText.t(context, 'طلب خالص', 'Net receivable'),
            Icons.trending_up_rounded,
            MaterialShapes.cookie9Sided,
          )
        : (
            AppText.t(context, 'بدهی خالص', 'Net payable'),
            Icons.trending_down_rounded,
            MaterialShapes.softBurst,
          );

    return Column(
      children: [
        Entrance(
          child: Material(
            color: scheme.primaryContainer,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(36),
              bottom: Radius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onOpenInsights,
              child: Stack(
                children: [
                  PositionedDirectional(
                    end: -58,
                    top: -66,
                    child: _ScrollSpin(
                      scroll: widget.scroll,
                      builder: (turns) => MorphShape(
                        shape: MaterialShapes.cookie12Sided,
                        color: scheme.primary.withValues(alpha: 0.13),
                        size: 230,
                        turns: turns,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                status,
                                style: text.titleMediumEmphasized?.copyWith(
                                  color: on,
                                ),
                              ),
                            ),
                            _ScrollSpin(
                              scroll: widget.scroll,
                              speed: -1.6,
                              builder: (turns) => ShapeIcon(
                                icon: icon,
                                shape: shape,
                                color: scheme.primary,
                                onColor: scheme.onPrimary,
                                size: 60,
                                turns: turns,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: AnimatedAmount(
                                  amount: net.abs(),
                                  sign: net > 0 ? '+' : (net < 0 ? '−' : ''),
                                  persianDigits: widget.persianDigits,
                                  style: text.displayMediumEmphasized?.copyWith(
                                    color: on,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed: () {
                                setState(() => _currencyTaps++);
                                widget.onToggleCurrency();
                              },
                              icon: SpringValue(
                                value: _currencyTaps.toDouble(),
                                spring: Springs.expressiveDefaultSpatial,
                                builder: (context, t, child) =>
                                    Transform.rotate(
                                      angle: t * 3.14159265,
                                      child: child,
                                    ),
                                child: const Icon(Icons.sync_rounded),
                              ),
                              label: Text(widget.currencyLabel),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ListenableBuilder(
                          listenable: widget.scroll,
                          builder: (context, _) => WavyBalanceBar(
                            credit: widget.receivable,
                            debt: widget.payable,
                            trackColor: on.withValues(alpha: 0.18),
                            phase: _offsetOf(widget.scroll) / 90,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Entrance(
          index: 1,
          child: Row(
            children: [
              Expanded(
                child: _TotalTile(
                  label: AppText.t(context, 'مجموع طلب', 'Receivable'),
                  amount: widget.receivable,
                  icon: Icons.south_west_rounded,
                  color: ledger.creditContainer,
                  onColor: ledger.onCreditContainer,
                  persianDigits: widget.persianDigits,
                  radius: const BorderRadiusDirectional.only(
                    topStart: Radius.circular(8),
                    topEnd: Radius.circular(8),
                    bottomEnd: Radius.circular(8),
                    bottomStart: Radius.circular(36),
                  ),
                  onTap: widget.onTapReceivable,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _TotalTile(
                  label: AppText.t(context, 'مجموع بدهی', 'Payable'),
                  amount: widget.payable,
                  icon: Icons.north_east_rounded,
                  color: ledger.debtContainer,
                  onColor: ledger.onDebtContainer,
                  persianDigits: widget.persianDigits,
                  radius: const BorderRadiusDirectional.only(
                    topStart: Radius.circular(8),
                    topEnd: Radius.circular(8),
                    bottomStart: Radius.circular(8),
                    bottomEnd: Radius.circular(36),
                  ),
                  onTap: widget.onTapPayable,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

double _offsetOf(ScrollController scroll) =>
    scroll.hasClients ? scroll.offset : 0;

/// Rotates its child on entrance, then with the scroll position.
class _ScrollSpin extends StatelessWidget {
  const _ScrollSpin({
    required this.scroll,
    required this.builder,
    this.speed = 1,
  });

  final ScrollController scroll;
  final double speed;
  final Widget Function(double turns) builder;

  @override
  Widget build(BuildContext context) {
    return SpringValue(
      from: 0,
      value: 1,
      spring: Springs.expressiveSlowSpatial,
      builder: (context, t, _) => ListenableBuilder(
        listenable: scroll,
        builder: (context, _) =>
            builder(((t - 1) * 0.6 + _offsetOf(scroll) / 900) * speed),
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
    required this.onColor,
    required this.persianDigits,
    required this.radius,
    required this.onTap,
  });

  final String label;
  final double amount;
  final IconData icon;
  final Color color;
  final Color onColor;
  final bool persianDigits;
  final BorderRadiusGeometry radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: color,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: onColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(color: onColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: AnimatedAmount(
                  amount: amount,
                  persianDigits: persianDigits,
                  style: text.titleLargeEmphasized?.copyWith(
                    color: onColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.contact,
    required this.currency,
    required this.currencyLabel,
    required this.persianDigits,
    required this.formatAmount,
  });

  final Contact contact;
  final Currency currency;
  final String currencyLabel;
  final bool persianDigits;
  final String Function(double) formatAmount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final balance = contact.totalBalanceIn(currency);
    final lastTx = contact.lastTransaction;

    final (statusLabel, amountColor) = balance > 0
        ? (AppText.t(context, 'طلب شما', 'You are owed'), ledger.credit)
        : balance < 0
        ? (AppText.t(context, 'بدهی شما', 'You owe'), ledger.debt)
        : (AppText.t(context, 'تسویه', 'Settled'), scheme.onSurfaceVariant);

    final description = lastTx?.description?.trim() ?? '';
    final note = contact.note?.trim() ?? '';
    final String subtitle;
    if (lastTx == null) {
      subtitle = note.isNotEmpty
          ? note
          : AppText.t(context, 'بدون تراکنش', 'No entries yet');
    } else if (description.isNotEmpty) {
      subtitle = description;
    } else {
      subtitle = lastTx.type == TransactionType.credit
          ? AppText.t(context, 'آخرین تراکنش: بستانکاری', 'Last: Credit')
          : AppText.t(context, 'آخرین تراکنش: بدهکاری', 'Last: Debt');
    }
    final time = lastTx == null
        ? null
        : PersianUtils.formatRelativeTime(
            lastTx.dateTime,
            isFa: AppText.isFa(context),
            persianDigits: persianDigits,
          );

    return Row(
      children: [
        ContactAvatar(
          contactId: contact.id,
          initials: contact.avatarInitials,
          colorIndex: contact.colorIndex,
          isPinned: contact.isPinned,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contact.name,
                style: text.titleMediumEmphasized,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                time == null ? subtitle : '$subtitle · $time',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (balance == 0)
          Text(
            statusLabel,
            style: text.labelLarge?.copyWith(color: amountColor),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatAmount(balance.abs()),
                style: text.titleMediumEmphasized?.copyWith(
                  color: amountColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                statusLabel,
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.index,
    required this.icon,
    required this.color,
    required this.onColor,
    required this.label,
    required this.onTap,
    this.labelColor,
    this.first = false,
    this.last = false,
  });

  final int index;
  final IconData icon;
  final Color color;
  final Color onColor;
  final Color? labelColor;
  final String label;
  final VoidCallback onTap;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Entrance(
      index: index,
      offset: 32,
      child: ListSegment(
        first: first,
        last: last,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: (_) => onTap(),
        child: Row(
          children: [
            ShapeIcon(icon: icon, color: color, onColor: onColor),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: labelColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
