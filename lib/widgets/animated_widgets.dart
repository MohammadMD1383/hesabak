import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../utils/persian_utils.dart';

/// Tactile press-scale wrapper with subtle haptic feedback.
class BouncyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enableHaptics;
  final BorderRadius? borderRadius;

  const BouncyTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.968,
    this.enableHaptics = true,
    this.borderRadius,
  });

  @override
  State<BouncyTap> createState() => _BouncyTapState();
}

class _BouncyTapState extends State<BouncyTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: interactive ? (_) => _setPressed(true) : null,
      onTapUp: interactive ? (_) => _setPressed(false) : null,
      onTapCancel: interactive ? () => _setPressed(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptics) {
                HapticFeedback.selectionClick();
              }
              widget.onTap?.call();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _setPressed(false);
              if (widget.enableHaptics) {
                HapticFeedback.mediumImpact();
              }
              widget.onLongPress?.call();
            },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Smooth staggered slide + fade + scale entrance for cards and bubbles.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final Offset offset;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 360),
    this.offset = const Offset(0, 14),
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    final cappedIndex = widget.index.clamp(0, 7);
    final totalMs = widget.duration.inMilliseconds + cappedIndex * 45;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    );

    final startFraction = totalMs == 0 ? 0.0 : (cappedIndex * 45) / totalMs;
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(startFraction, 1.0, curve: Curves.easeOutCubic),
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slide = Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(curve);
    _scale = Tween<double>(begin: 0.97, end: 1.0).animate(curve);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: Transform.scale(
              scale: _scale.value,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Animated rolling monetary counter using tabular figures for zero layout jitter.
class AnimatedBalanceText extends StatelessWidget {
  final double amount;
  final String suffix;
  final String prefix;
  final TextStyle? style;
  final bool persianDigits;
  final Duration duration;
  final TextAlign? textAlign;
  final int maxLines;

  const AnimatedBalanceText({
    super.key,
    required this.amount,
    this.suffix = '',
    this.prefix = '',
    this.style,
    this.persianDigits = false,
    this.duration = const Duration(milliseconds: 520),
    this.textAlign,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount),
      duration: duration,
      curve: Curves.easeOutExpo,
      builder: (context, value, _) {
        final formatted = PersianUtils.formatAmount(
          value.abs() < 0.05 ? 0 : value,
          persianDigits: persianDigits,
        );
        final text = '$prefix$formatted${suffix.isEmpty ? '' : ' $suffix'}';
        return Text(
          text,
          style: effectiveStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

/// Subtle radial aurora background layer giving 2027 spatial depth.
class AmbientCanvas extends StatelessWidget {
  final Widget child;
  final Color? topTint;

  const AmbientCanvas({
    super.key,
    required this.child,
    this.topTint,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = topTint ?? palette.accent;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.canvas,
                gradient: RadialGradient(
                  center: const Alignment(0.0, -1.1),
                  radius: 1.25,
                  colors: [
                    tint.withValues(alpha: isDark ? 0.22 : 0.12),
                    palette.accentSecondary
                        .withValues(alpha: isDark ? 0.08 : 0.04),
                    palette.canvas.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Hero-enabled gradient avatar with subtle inner sheen and optional pin indicator.
class ContactAvatar extends StatelessWidget {
  final String contactId;
  final String initials;
  final int colorIndex;
  final double size;
  final bool isPinned;
  final bool enableHero;

  const ContactAvatar({
    super.key,
    required this.contactId,
    required this.initials,
    this.colorIndex = 0,
    this.size = 48,
    this.isPinned = false,
    this.enableHero = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HesabakPalette.avatarGradientFor(contactId, colorIndex);
    final radius = BorderRadius.circular(size * 0.34);

    final core = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.first.withValues(alpha: 0.30),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.40,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ),
        if (isPinned)
          Positioned(
            top: -3,
            right: -3,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                shape: BoxShape.circle,
                border: Border.all(
                  color: HesabakPalette.of(context).surface,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.push_pin_rounded,
                size: 10,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (!enableHero) return core;
    return Hero(
      tag: 'contact_avatar_$contactId',
      child: Material(
        color: Colors.transparent,
        child: core,
      ),
    );
  }
}

class SegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;
  final Color? activeColor;

  const SegmentOption({
    required this.value,
    required this.label,
    this.icon,
    this.activeColor,
  });
}

/// Sliding-pill segmented switcher with spring indicator and custom active tints.
class AnimatedSegmentedControl<T> extends StatelessWidget {
  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final EdgeInsetsGeometry padding;

  const AnimatedSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 44,
    this.padding = const EdgeInsets.all(4),
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedIndex =
        options.indexWhere((o) => o.value == selected).clamp(0, options.length - 1);
    final activeOption = options[selectedIndex];
    final activeTint = activeOption.activeColor ?? palette.accent;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / options.length;
          final visualIndex =
              isRtl ? (options.length - 1 - selectedIndex) : selectedIndex;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: visualIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: activeTint.withValues(alpha: isDark ? 0.24 : 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: activeTint.withValues(alpha: isDark ? 0.55 : 0.35),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeTint.withValues(alpha: 0.14),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: options.map((option) {
                  final isSelected = option.value == selected;
                  final fgColor = isSelected
                      ? (option.activeColor ?? palette.accent)
                      : palette.textSecondary;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (!isSelected) {
                          HapticFeedback.selectionClick();
                          onChanged(option.value);
                        }
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: fgColor,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (option.icon != null) ...[
                                Icon(option.icon, size: 15, color: fgColor),
                                const SizedBox(width: 5),
                              ],
                              Flexible(
                                child: Text(
                                  option.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Animated fluid credit vs. debt ratio bar used in hero dashboard cards.
class FluidBalanceBar extends StatelessWidget {
  final double credit;
  final double debt;
  final double height;

  const FluidBalanceBar({
    super.key,
    required this.credit,
    required this.debt,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final total = credit + debt;
    final creditRatio = total <= 0 ? 0.5 : (credit / total).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: Colors.white.withValues(alpha: 0.14),
        child: total <= 0
            ? const SizedBox.expand()
            : TweenAnimationBuilder<double>(
                tween: Tween<double>(end: creditRatio),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (context, ratio, _) {
                  return Row(
                    children: [
                      if (ratio > 0.001)
                        Expanded(
                          flex: (ratio * 1000).round().clamp(1, 1000),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF34D399), Color(0xFF10B981)],
                              ),
                            ),
                          ),
                        ),
                      if (ratio > 0.02 && ratio < 0.98)
                        const SizedBox(width: 3),
                      if (1 - ratio > 0.001)
                        Expanded(
                          flex: ((1 - ratio) * 1000).round().clamp(1, 1000),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Animated custom donut ring chart for the financial insights sheet.
class AnimatedDonutChart extends StatelessWidget {
  final double credit;
  final double debt;
  final double size;
  final Widget center;

  const AnimatedDonutChart({
    super.key,
    required this.credit,
    required this.debt,
    required this.center,
    this.size = 168,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _DonutRingPainter(
                  credit: credit,
                  debt: debt,
                  progress: progress,
                  creditColor: palette.credit,
                  debtColor: palette.debt,
                  trackColor: palette.hairline,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: center,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DonutRingPainter extends CustomPainter {
  final double credit;
  final double debt;
  final double progress;
  final Color creditColor;
  final Color debtColor;
  final Color trackColor;

  _DonutRingPainter({
    required this.credit,
    required this.debt,
    required this.progress,
    required this.creditColor,
    required this.debtColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 16.0;
    final rect = Offset.zero & size;
    final deflated = rect.deflate(strokeWidth / 2);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(deflated, 0, math.pi * 2, false, trackPaint);

    final total = credit + debt;
    if (total <= 0) return;

    final gap = (credit > 0 && debt > 0) ? 0.08 : 0.0;
    final fullSweep = (math.pi * 2 - gap * 2) * progress;
    final creditSweep = fullSweep * (credit / total);
    final debtSweep = fullSweep * (debt / total);

    const startAngle = -math.pi / 2;

    if (creditSweep > 0.001) {
      final creditPaint = Paint()
        ..color = creditColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(deflated, startAngle, creditSweep, false, creditPaint);
    }

    if (debtSweep > 0.001) {
      final debtPaint = Paint()
        ..color = debtColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        deflated,
        startAngle + creditSweep + gap,
        debtSweep,
        false,
        debtPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) {
    return oldDelegate.credit != credit ||
        oldDelegate.debt != debt ||
        oldDelegate.progress != progress;
  }
}

/// One-shot celebratory sparkle burst (finite animation, battery & test safe).
class CelebrationSparkles extends StatefulWidget {
  final int triggerCount;

  const CelebrationSparkles({super.key, required this.triggerCount});

  @override
  State<CelebrationSparkles> createState() => _CelebrationSparklesState();
}

class _CelebrationSparklesState extends State<CelebrationSparkles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void didUpdateWidget(covariant CelebrationSparkles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount > oldWidget.triggerCount) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isDismissed || _controller.isCompleted) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _SparklePainter(progress: _controller.value),
          );
        },
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  final double progress;
  static const List<Color> _colors = [
    Color(0xFF34D399),
    Color(0xFF2DD4BF),
    Color(0xFFFBBF24),
    Color(0xFF818CF8),
    Color(0xFFFB7185),
  ];

  _SparklePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.28);
    final eased = Curves.easeOutCubic.transform(progress);
    final opacity = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);

    for (int i = 0; i < 24; i++) {
      final angle = (i / 24) * math.pi * 2 + (i % 3) * 0.17;
      final speed = 60.0 + (i % 5) * 32.0;
      final dx = math.cos(angle) * speed * eased;
      final dy = math.sin(angle) * speed * eased + 48 * progress * progress;
      final radius = (3.5 + (i % 3) * 1.5) * (1 - progress * 0.45);

      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: opacity);
      canvas.drawCircle(origin + Offset(dx, dy), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Modern illustrated empty state card with gentle entrance.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return Center(
      child: StaggeredEntrance(
        index: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      palette.accent.withValues(alpha: 0.18),
                      palette.accentSecondary.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: 0.25),
                    width: 1.2,
                  ),
                ),
                child: Icon(icon, size: 38, color: palette.accent),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: palette.textSecondary,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 22),
                BouncyTap(
                  onTap: onAction,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: [palette.accent, palette.accentSecondary],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette.accent.withValues(alpha: 0.30),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          actionLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
