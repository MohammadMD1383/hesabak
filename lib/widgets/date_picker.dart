import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../utils/app_text.dart';
import '../utils/persian_utils.dart';

/// Asks for the day of an entry: a Shamsi calendar in Persian, the Material
/// one in English. The time of day of [initial] is kept.
Future<DateTime?> pickEntryDate(
  BuildContext context, {
  required DateTime initial,
  required bool persianDigits,
}) async {
  final now = DateTime.now();
  final day = DateTime(initial.year, initial.month, initial.day);
  var first = DateTime(2015);
  var last = DateTime(now.year, now.month, now.day + 365);
  // Restored backups can hold dates outside the usual range.
  if (day.isBefore(first)) first = day;
  if (day.isAfter(last)) last = day;

  final picked = AppText.isFa(context)
      ? await showDialog<DateTime>(
          context: context,
          builder: (_) => ShamsiDatePickerDialog(
            initial: day,
            first: first,
            last: last,
            persianDigits: persianDigits,
          ),
        )
      : await showDatePicker(
          context: context,
          initialDate: day,
          firstDate: first,
          lastDate: last,
        );
  if (picked == null) return null;
  return DateTime(
    picked.year,
    picked.month,
    picked.day,
    initial.hour,
    initial.minute,
  );
}

/// Shamsi month calendar. Swipe or use the arrows to change month, or tap the
/// month name to jump to another month and year.
class ShamsiDatePickerDialog extends StatefulWidget {
  const ShamsiDatePickerDialog({
    super.key,
    required this.initial,
    required this.first,
    required this.last,
    required this.persianDigits,
  });

  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final bool persianDigits;

  @override
  State<ShamsiDatePickerDialog> createState() => _ShamsiDatePickerDialogState();
}

class _ShamsiDatePickerDialogState extends State<ShamsiDatePickerDialog> {
  static const double _rowHeight = 40;
  static const double _bodyHeight = _rowHeight * 7;

  late final int _firstMonth = _indexOf(JalaliDate.fromDateTime(widget.first));
  late final int _lastMonth = _indexOf(JalaliDate.fromDateTime(widget.last));
  late JalaliDate _selected = JalaliDate.fromDateTime(widget.initial);
  late int _month = _indexOf(_selected);
  late PageController _pages = PageController(
    initialPage: _month - _firstMonth,
  );
  bool _choosingMonth = false;
  late int _shownYear = _selected.year;

  /// Months counted from year 0, so consecutive months differ by one.
  static int _indexOf(JalaliDate d) => d.year * 12 + d.month - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  String _digits(Object value) =>
      widget.persianDigits ? PersianUtils.toPersianDigits('$value') : '$value';

  bool _isEnabled(JalaliDate d) {
    final day = d.toDateTime();
    return !day.isBefore(widget.first) && !day.isAfter(widget.last);
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    if (_choosingMonth) {
      setState(() => _shownYear += by);
      return;
    }
    _pages.animateToPage(
      _month + by - _firstMonth,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOutCubicEmphasized,
    );
  }

  void _showMonth(int index) {
    // The calendar was replaced by the month list, so it needs a controller
    // that starts on the new page.
    final old = _pages;
    setState(() {
      _month = index;
      _pages = PageController(initialPage: index - _firstMonth);
      _choosingMonth = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _toggleMonthList() {
    HapticFeedback.selectionClick();
    if (_choosingMonth) {
      _showMonth(_month);
    } else {
      setState(() {
        _shownYear = _month ~/ 12;
        _choosingMonth = true;
      });
    }
  }

  void _selectToday() {
    HapticFeedback.selectionClick();
    final today = JalaliDate.fromDateTime(DateTime.now());
    setState(() => _selected = today);
    _showMonth(_indexOf(today));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final canGoBack = _choosingMonth
        ? _shownYear > _firstMonth ~/ 12
        : _month > _firstMonth;
    final canGoForward = _choosingMonth
        ? _shownYear < _lastMonth ~/ 12
        : _month < _lastMonth;
    final title = _choosingMonth
        ? _digits(_shownYear)
        : '${JalaliDate.monthNamesFa[_month % 12]} ${_digits(_month ~/ 12)}';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${_selected.weekdayNameFa} '
                    '${_selected.formatLong(persianDigits: widget.persianDigits)}',
                    style: text.titleLargeEmphasized?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    IconButton(
                      onPressed: canGoBack ? () => _step(-1) : null,
                      // Mirrored in right-to-left, so this points right.
                      icon: const Icon(Icons.chevron_left_rounded),
                      tooltip: _choosingMonth ? 'سال قبل' : 'ماه قبل',
                    ),
                    Expanded(
                      child: Center(
                        child: TextButton.icon(
                          onPressed: _toggleMonthList,
                          iconAlignment: IconAlignment.end,
                          icon: Icon(
                            _choosingMonth
                                ? Icons.arrow_drop_up_rounded
                                : Icons.arrow_drop_down_rounded,
                          ),
                          label: Text(title),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: canGoForward ? () => _step(1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                      tooltip: _choosingMonth ? 'سال بعد' : 'ماه بعد',
                    ),
                  ],
                ),
                SizedBox(
                  height: _bodyHeight,
                  child: _choosingMonth
                      ? _buildMonthList(scheme, text)
                      : _buildCalendar(scheme, text),
                ),
                const SizedBox(height: 4),
                // Wraps onto two lines when the system font is large.
                OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _selectToday,
                      child: const Text('امروز'),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('انصراف'),
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(context, _selected.toDateTime()),
                          child: const Text('تایید'),
                        ),
                      ],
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

  Widget _buildCalendar(ColorScheme scheme, TextTheme text) {
    return Column(
      children: [
        SizedBox(
          height: _rowHeight,
          child: Row(
            children: [
              for (final (i, name) in const [
                'ش',
                'ی',
                'د',
                'س',
                'چ',
                'پ',
                'ج',
              ].indexed)
                Expanded(
                  child: Center(
                    child: Text(
                      name,
                      style: text.labelMedium?.copyWith(
                        color: i == 6 ? scheme.error : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: _lastMonth - _firstMonth + 1,
            onPageChanged: (page) =>
                setState(() => _month = _firstMonth + page),
            itemBuilder: (context, page) =>
                _buildMonth(_firstMonth + page, scheme, text),
          ),
        ),
      ],
    );
  }

  Widget _buildMonth(int index, ColorScheme scheme, TextTheme text) {
    final year = index ~/ 12;
    final month = index % 12 + 1;
    final offset = JalaliDate(year, month, 1).weekdayIndex;
    final length = JalaliDate.monthLength(year, month);
    return Column(
      children: [
        for (var week = 0; week < 6; week++)
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: switch (week * 7 + column - offset + 1) {
                      final day when day >= 1 && day <= length => _buildDay(
                        JalaliDate(year, month, day),
                        scheme,
                        text,
                        isFriday: column == 6,
                      ),
                      _ => const SizedBox(),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDay(
    JalaliDate date,
    ColorScheme scheme,
    TextTheme text, {
    required bool isFriday,
  }) {
    final selected = date == _selected;
    final isToday = date == JalaliDate.fromDateTime(DateTime.now());
    final enabled = _isEnabled(date);
    final color = selected
        ? scheme.onPrimary
        : isFriday
        ? scheme.error
        : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${date.weekdayNameFa} '
          '${date.formatLong(persianDigits: widget.persianDigits)}',
      excludeSemantics: true,
      onTap: enabled ? () => setState(() => _selected = date) : null,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: selected ? scheme.primary : Colors.transparent,
          shape: CircleBorder(
            side: isToday && !selected
                ? BorderSide(color: scheme.primary)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    setState(() => _selected = date);
                  }
                : null,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _digits(date.day),
                  style: text.bodyMedium?.copyWith(
                    color: enabled ? color : color.withValues(alpha: 0.35),
                    fontWeight: selected || isToday ? FontWeight.w700 : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthList(ColorScheme scheme, TextTheme text) {
    return Column(
      children: [
        for (var row = 0; row < 4; row++)
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < 3; column++)
                  Expanded(
                    child: _buildMonthButton(row * 3 + column, scheme, text),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMonthButton(int month, ColorScheme scheme, TextTheme text) {
    final index = _shownYear * 12 + month;
    final enabled = index >= _firstMonth && index <= _lastMonth;
    final current = index == _month;
    final color = current ? scheme.onPrimary : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Material(
        color: current ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  _showMonth(index);
                }
              : null,
          child: Center(
            child: Text(
              JalaliDate.monthNamesFa[month],
              style: text.labelLarge?.copyWith(
                color: enabled ? color : color.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
