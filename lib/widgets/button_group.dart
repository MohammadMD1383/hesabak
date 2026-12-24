import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/motion.dart';

class ButtonGroupOption<T> {
  const ButtonGroupOption({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.color,
    this.onColor,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? count;

  /// Selected colors. Defaults to the primary role.
  final Color? color;
  final Color? onColor;
}

/// Connected button group. The selected button swells into a pill, and a
/// pressed button pushes its neighbors aside.
class ConnectedButtonGroup<T> extends StatefulWidget {
  const ConnectedButtonGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 38,
  });

  final List<ButtonGroupOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  State<ConnectedButtonGroup<T>> createState() =>
      _ConnectedButtonGroupState<T>();
}

class _ConnectedButtonGroupState<T> extends State<ConnectedButtonGroup<T>>
    with TickerProviderStateMixin {
  static const double _gap = 3;

  late final List<SpringController> _select = [
    for (final option in widget.options)
      SpringController(
        vsync: this,
        value: option.value == widget.selected ? 1 : 0,
      ),
  ];
  late final List<SpringController> _press = [
    for (final _ in widget.options) SpringController(vsync: this),
  ];
  late final Listenable _all = Listenable.merge([
    for (final s in _select) s.listenable,
    for (final s in _press) s.listenable,
  ]);

  @override
  void didUpdateWidget(covariant ConnectedButtonGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(oldWidget.options.length == widget.options.length);
    if (oldWidget.selected == widget.selected) return;
    for (var i = 0; i < _select.length; i++) {
      final target = widget.options[i].value == widget.selected ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _select[i].jumpTo(target);
      } else {
        _select[i].animateTo(target);
      }
    }
  }

  @override
  void dispose() {
    for (final s in [..._select, ..._press]) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.options.length;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: _all,
          builder: (context, _) {
            final weights = [
              for (var i = 0; i < count; i++)
                1 + 0.22 * _select[i].value + 0.18 * _press[i].value,
            ];
            final total = weights.reduce((a, b) => a + b);
            final available = constraints.maxWidth - _gap * (count - 1);
            var start = 0.0;
            final children = <Widget>[];
            for (var i = 0; i < count; i++) {
              final width = available * weights[i] / total;
              children.add(
                PositionedDirectional(
                  start: start,
                  top: 0,
                  bottom: 0,
                  width: width,
                  child: _buildButton(context, i, rtl),
                ),
              );
              start += width + _gap;
            }
            return Stack(children: children);
          },
        ),
      ),
    );
  }

  Widget _buildButton(BuildContext context, int i, bool rtl) {
    final scheme = Theme.of(context).colorScheme;
    final option = widget.options[i];
    final t = _select[i].value;
    final tone = t.clamp(0.0, 1.0);
    final background = Color.lerp(
      scheme.surfaceContainerHighest,
      option.color ?? scheme.primary,
      tone,
    )!;
    final foreground = Color.lerp(
      scheme.onSurfaceVariant,
      option.onColor ?? scheme.onPrimary,
      tone,
    )!;

    final full = widget.height / 2;
    final inner = (8 + (full - 8) * t - 4 * _press[i].value).clamp(2.0, full);
    final outerStart = Radius.circular(i == 0 ? full : inner);
    final outerEnd = Radius.circular(
      i == widget.options.length - 1 ? full : inner,
    );
    final radius = BorderRadius.horizontal(
      left: rtl ? outerEnd : outerStart,
      right: rtl ? outerStart : outerEnd,
    );

    final isSelected = option.value == widget.selected;
    return Semantics(
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: background,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (v) => _press[i].animateTo(v ? 1 : 0),
          onTap: () {
            if (isSelected) return;
            HapticFeedback.selectionClick();
            widget.onChanged(option.value);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (option.icon != null) ...[
                      Icon(option.icon, size: 16, color: foreground),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      option.label,
                      style: Theme.of(context).textTheme.labelLargeEmphasized
                          ?.copyWith(color: foreground),
                    ),
                    if (option.count != null) ...[
                      const SizedBox(width: 5),
                      Text(
                        option.count!,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: foreground.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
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
