import 'package:material_ui/material_ui.dart';
import '../models/contact.dart';
import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../utils/app_text.dart';
import '../utils/persian_utils.dart';
import '../widgets/animated_widgets.dart';

class InsightsSheet extends StatelessWidget {
  final List<Contact> contacts;
  final Currency currency;
  final bool usePersianDigits;
  final ValueChanged<Contact> onContactSelected;

  const InsightsSheet({
    super.key,
    required this.contacts,
    required this.currency,
    required this.usePersianDigits,
    required this.onContactSelected,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final isFa = AppText.isFa(context);
    final faDigits = isFa && usePersianDigits;
    final unit = currency == Currency.toman
        ? AppText.t(context, 'تومان', 'Toman')
        : AppText.t(context, 'ریال', 'Rial');

    double totalReceivable = 0;
    double totalPayable = 0;
    int settledCount = 0;
    int totalTxCount = 0;

    final List<({Contact contact, double balance})> creditors = [];
    final List<({Contact contact, double balance})> debtors = [];

    for (final c in contacts) {
      totalTxCount += c.transactions.length;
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
    final maxItem = [
      if (creditors.isNotEmpty) creditors.first.balance,
      if (debtors.isNotEmpty) debtors.first.balance,
      1.0,
    ].reduce((a, b) => a > b ? a : b);

    String fmtCount(int value) {
      final raw = value.toString();
      return faDigits ? PersianUtils.toPersianDigits(raw) : raw;
    }

    return Directionality(
      textDirection: AppText.direction(context),
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: palette.hairline)),
            ),
            child: ListView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(context).padding.bottom + 24,
              ),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: palette.hairline.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.insights_rounded,
                        color: palette.accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppText.t(context, 'نمای کلی مالی', 'Financial Insights'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            AppText.t(
                              context,
                              'خلاصه تراز، طلب‌ها و بدهی‌های شما',
                              'Overview of your receivables and payables',
                            ),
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
                const SizedBox(height: 24),
                Center(
                  child: AnimatedDonutChart(
                    credit: totalReceivable,
                    debt: totalPayable,
                    size: 184,
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          net == 0
                              ? AppText.t(context, 'تسویه', 'Settled')
                              : (net > 0
                                  ? AppText.t(context, 'تراز مثبت', 'Net Credit')
                                  : AppText.t(context, 'تراز منفی', 'Net Debt')),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AnimatedBalanceText(
                            amount: net.abs(),
                            persianDigits: faDigits,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: net == 0
                                  ? palette.textPrimary
                                  : (net > 0 ? palette.credit : palette.debt),
                            ),
                          ),
                        ),
                        Text(
                          unit,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        label: AppText.t(context, 'مخاطبین', 'Contacts'),
                        value: fmtCount(contacts.length),
                        icon: Icons.people_alt_rounded,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricTile(
                        label: AppText.t(context, 'تراکنش‌ها', 'Entries'),
                        value: fmtCount(totalTxCount),
                        icon: Icons.swap_vert_rounded,
                        color: palette.event,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricTile(
                        label: AppText.t(context, 'تسویه‌شده', 'Settled'),
                        value: fmtCount(settledCount),
                        icon: Icons.verified_rounded,
                        color: palette.credit,
                      ),
                    ),
                  ],
                ),
                if (creditors.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(
                    title: AppText.t(context, 'بیشترین طلب شما', 'Top Receivables'),
                    color: palette.credit,
                  ),
                  const SizedBox(height: 10),
                  ...creditors.take(4).map(
                        (item) => _RankedContactRow(
                          contact: item.contact,
                          amount: item.balance,
                          maxAmount: maxItem,
                          unit: unit,
                          color: palette.credit,
                          persianDigits: faDigits,
                          onTap: () {
                            Navigator.pop(context);
                            onContactSelected(item.contact);
                          },
                        ),
                      ),
                ],
                if (debtors.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _SectionTitle(
                    title: AppText.t(context, 'بیشترین بدهی شما', 'Top Payables'),
                    color: palette.debt,
                  ),
                  const SizedBox(height: 10),
                  ...debtors.take(4).map(
                        (item) => _RankedContactRow(
                          contact: item.contact,
                          amount: item.balance,
                          maxAmount: maxItem,
                          unit: unit,
                          color: palette.debt,
                          persianDigits: faDigits,
                          onTap: () {
                            Navigator.pop(context);
                            onContactSelected(item.contact);
                          },
                        ),
                      ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: palette.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final Color color;

  const _SectionTitle({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HesabakPalette.of(context).textPrimary,
          ),
        ),
      ],
    );
  }
}

class _RankedContactRow extends StatelessWidget {
  final Contact contact;
  final double amount;
  final double maxAmount;
  final String unit;
  final Color color;
  final bool persianDigits;
  final VoidCallback onTap;

  const _RankedContactRow({
    required this.contact,
    required this.amount,
    required this.maxAmount,
    required this.unit,
    required this.color,
    required this.persianDigits,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final ratio = (amount / maxAmount).clamp(0.06, 1.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BouncyTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.hairline),
          ),
          child: Row(
            children: [
              ContactAvatar(
                contactId: contact.id,
                initials: contact.avatarInitials,
                colorIndex: contact.colorIndex,
                size: 40,
                enableHero: false,
              ),
              const SizedBox(width: 12),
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
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${PersianUtils.formatAmount(amount, persianDigits: persianDigits)} $unit',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        height: 6,
                        child: Stack(
                          children: [
                            Container(color: palette.hairline),
                            FractionallySizedBox(
                              widthFactor: ratio,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
