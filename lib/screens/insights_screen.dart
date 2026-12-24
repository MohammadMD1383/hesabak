import 'package:material_ui/material_ui.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../utils/app_text.dart';
import '../utils/persian_utils.dart';
import '../widgets/balance_visuals.dart';
import '../widgets/segmented_list.dart';
import '../widgets/shapes.dart';

typedef _Ranked = ({Contact contact, double balance});

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({
    super.key,
    required this.contacts,
    required this.currency,
    required this.usePersianDigits,
    required this.onContactSelected,
  });

  final List<Contact> contacts;
  final Currency currency;
  final bool usePersianDigits;

  /// Called with the tapped row's bounds, so the ledger can open from it.
  final void Function(Contact contact, Rect source) onContactSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final faDigits = AppText.isFa(context) && usePersianDigits;
    final unit = currency == Currency.toman
        ? AppText.t(context, 'تومان', 'Toman')
        : AppText.t(context, 'ریال', 'Rial');

    double totalReceivable = 0;
    double totalPayable = 0;
    int settledCount = 0;
    int entryCount = 0;
    final creditors = <_Ranked>[];
    final debtors = <_Ranked>[];
    for (final c in contacts) {
      entryCount += c.transactions.length;
      final b = c.totalBalanceIn(currency);
      if (b > 0) {
        totalReceivable += b;
        creditors.add((contact: c, balance: b));
      } else if (b < 0) {
        totalPayable += b.abs();
        debtors.add((contact: c, balance: b.abs()));
      } else {
        settledCount++;
      }
    }
    creditors.sort((a, b) => b.balance.compareTo(a.balance));
    debtors.sort((a, b) => b.balance.compareTo(a.balance));

    final net = totalReceivable - totalPayable;
    final largest = [
      if (creditors.isNotEmpty) creditors.first.balance,
      if (debtors.isNotEmpty) debtors.first.balance,
      1.0,
    ].reduce((a, b) => a > b ? a : b);

    String count(int value) =>
        faDigits ? PersianUtils.toPersianDigits('$value') : '$value';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 12,
            16,
            24,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                AppText.t(context, 'نمای کلی مالی', 'Financial Insights'),
                style: text.titleLargeEmphasized?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: WavyBalanceRing(
                credit: totalReceivable,
                debt: totalPayable,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      net == 0
                          ? AppText.t(context, 'تسویه', 'Settled')
                          : (net > 0
                                ? AppText.t(context, 'تراز مثبت', 'Net Credit')
                                : AppText.t(context, 'تراز منفی', 'Net Debt')),
                      style: text.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedAmount(
                        amount: net.abs(),
                        persianDigits: faDigits,
                        style: text.headlineSmallEmphasized?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: net == 0
                              ? scheme.onSurface
                              : (net > 0 ? ledger.credit : ledger.debt),
                        ),
                      ),
                    ),
                    Text(
                      unit,
                      style: text.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (i, label, value, icon, shape, color, onColor) in [
                  (
                    1,
                    AppText.t(context, 'مخاطبین', 'Contacts'),
                    contacts.length,
                    Icons.people_alt_rounded,
                    MaterialShapes.cookie9Sided,
                    scheme.primaryContainer,
                    scheme.onPrimaryContainer,
                  ),
                  (
                    2,
                    AppText.t(context, 'تراکنش‌ها', 'Entries'),
                    entryCount,
                    Icons.receipt_long_rounded,
                    MaterialShapes.clover4Leaf,
                    scheme.tertiaryContainer,
                    scheme.onTertiaryContainer,
                  ),
                  (
                    3,
                    AppText.t(context, 'تسویه‌شده', 'Settled'),
                    settledCount,
                    Icons.done_all_rounded,
                    MaterialShapes.sunny,
                    scheme.secondaryContainer,
                    scheme.onSecondaryContainer,
                  ),
                ]) ...[
                  if (i > 1) const SizedBox(width: 8),
                  Expanded(
                    child: Entrance(
                      index: i,
                      child: _MetricTile(
                        label: label,
                        value: count(value),
                        icon: icon,
                        shape: shape,
                        color: color,
                        onColor: onColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            ..._ranking(
              title: AppText.t(context, 'بیشترین طلب شما', 'Top Receivables'),
              items: creditors,
              largest: largest,
              color: ledger.credit,
              faDigits: faDigits,
              indexOffset: 4,
            ),
            ..._ranking(
              title: AppText.t(context, 'بیشترین بدهی شما', 'Top Payables'),
              items: debtors,
              largest: largest,
              color: ledger.debt,
              faDigits: faDigits,
              indexOffset: 6,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _ranking({
    required String title,
    required List<_Ranked> items,
    required double largest,
    required Color color,
    required bool faDigits,
    required int indexOffset,
  }) {
    if (items.isEmpty) return const [];
    final top = items.take(4).toList();
    return [
      const SizedBox(height: 18),
      SectionLabel(title, color: color),
      for (final (i, item) in top.indexed)
        Entrance(
          index: i + indexOffset,
          child: ListSegment(
            first: i == 0,
            last: i == top.length - 1,
            onTap: (rect) => onContactSelected(item.contact, rect),
            child: _RankedRow(
              item: item,
              ratio: (item.balance / largest).clamp(0.05, 1.0),
              color: color,
              persianDigits: faDigits,
              index: i + indexOffset,
            ),
          ),
        ),
    ];
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.shape,
    required this.color,
    required this.onColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final RoundedPolygon shape;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ShapeIcon(
                icon: icon,
                shape: shape,
                color: onColor,
                onColor: color,
                size: 28,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: text.titleLargeEmphasized?.copyWith(
                      color: onColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: text.labelMedium?.copyWith(color: onColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _RankedRow extends StatelessWidget {
  const _RankedRow({
    required this.item,
    required this.ratio,
    required this.color,
    required this.persianDigits,
    required this.index,
  });

  final _Ranked item;
  final double ratio;
  final Color color;
  final bool persianDigits;
  final int index;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final contact = item.contact;
    return Row(
      children: [
        ContactAvatar(
          contactId: contact.id,
          initials: contact.avatarInitials,
          colorIndex: contact.colorIndex,
          size: 38,
          enableHero: false,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      contact.name,
                      style: text.titleMediumEmphasized,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    PersianUtils.formatAmount(
                      item.balance,
                      persianDigits: persianDigits,
                    ),
                    style: text.titleMediumEmphasized?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SpringValue(
                from: 0,
                value: ratio,
                spring: Springs.expressiveSlowSpatial,
                delay: Duration(milliseconds: 60 * index),
                builder: (context, t, _) => LinearProgressIndicator(
                  value: t.clamp(0.0, 1.0),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.16),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
