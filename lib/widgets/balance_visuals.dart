import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../utils/persian_utils.dart';

/// Amount that counts up or down to its new value.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount({
    super.key,
    required this.amount,
    this.prefix = '',
    this.suffix = '',
    this.sign = '',
    this.style,
    this.persianDigits = false,
  });

  final double amount;
  final String prefix;
  final String suffix;

  /// Kept on the left of the digits even in right-to-left text.
  final String sign;
  final TextStyle? style;
  final bool persianDigits;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutExpo,
      builder: (context, value, _) {
        // Count in whole units; decimals would flicker while rolling.
        final shown = value == amount ? value : value.roundToDouble();
        final digits = PersianUtils.formatAmount(
          shown,
          persianDigits: persianDigits,
        );
        final number = sign.isEmpty ? digits : '\u2066$sign$digits\u2069';
        return Text(
          '$prefix$number${suffix.isEmpty ? '' : ' $suffix'}',
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

/// Splits the line between what you are owed and what you owe. The larger
/// side ripples, like a Material wavy progress indicator.
class WavyBalanceBar extends StatelessWidget {
  const WavyBalanceBar({
    super.key,
    required this.credit,
    required this.debt,
    required this.trackColor,
    this.phase = 0,
  });

  final double credit;
  final double debt;
  final Color trackColor;

  /// Shifts the wave, in wavelengths.
  final double phase;

  @override
  Widget build(BuildContext context) {
    final colors = LedgerColors.of(context);
    final total = credit + debt;
    final ratio = total <= 0 ? 0.5 : credit / total;
    return SizedBox(
      height: 20,
      width: double.infinity,
      child: SpringValue(
        value: total <= 0 ? 0 : 1,
        from: 0,
        spring: Springs.expressiveSlowSpatial,
        builder: (context, reveal, _) => SpringValue(
          value: ratio,
          spring: Springs.expressiveSlowSpatial,
          builder: (context, split, _) => CustomPaint(
            painter: _WavyBarPainter(
              ratio: split.clamp(0.0, 1.0),
              reveal: reveal,
              phase: phase + reveal * 2,
              credit: colors.credit,
              debt: colors.debt,
              track: trackColor,
              rtl: Directionality.of(context) == TextDirection.rtl,
            ),
          ),
        ),
      ),
    );
  }
}

class _WavyBarPainter extends CustomPainter {
  _WavyBarPainter({
    required this.ratio,
    required this.reveal,
    required this.phase,
    required this.credit,
    required this.debt,
    required this.track,
    required this.rtl,
  });

  static const double _stroke = 7;
  static const double _wavelength = 34;
  static const double _amplitude = 4.5;

  final double ratio;
  final double reveal;
  final double phase;
  final Color credit;
  final Color debt;
  final Color track;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _stroke;
    final y = size.height / 2;
    const cap = _stroke / 2;

    canvas.drawLine(
      Offset(cap, y),
      Offset(size.width - cap, y),
      paint
        ..color = track.withValues(alpha: track.a * (1 - reveal).clamp(0, 1)),
    );
    if (reveal <= 0.01) return;

    // Each side draws outward from its own edge and they meet at the split.
    final shown = reveal.clamp(0.0, 1.0);
    final both = ratio > 0.001 && ratio < 0.999;
    final gap = both ? _stroke + 3 : 0.0;
    final usable = size.width - _stroke - gap;
    final creditEnd = cap + usable * ratio * shown;
    final debtStart = size.width - cap - usable * (1 - ratio) * shown;

    void segment(double from, double to, Color color, bool wavy) {
      if (to - from < 0.5) return;
      final path = Path()..moveTo(from, _y(from, y, from, to, wavy));
      for (var x = from + 2; x < to; x += 2) {
        path.lineTo(x, _y(x, y, from, to, wavy));
      }
      path.lineTo(to, _y(to, y, from, to, wavy));
      canvas.drawPath(path, paint..color = color);
    }

    if (ratio > 0.001) segment(cap, creditEnd, credit, ratio >= 0.5);
    if (ratio < 0.999) {
      segment(debtStart, size.width - cap, debt, ratio < 0.5);
    }
  }

  double _y(double x, double center, double from, double to, bool wavy) {
    if (!wavy) return center;
    // Flatten the wave at both ends so the round caps sit on the center line.
    final edge = (math.min(x - from, to - x) / 14).clamp(0.0, 1.0);
    return center +
        math.sin((x / _wavelength - phase) * 2 * math.pi) *
            _amplitude *
            edge *
            reveal;
  }

  @override
  bool shouldRepaint(covariant _WavyBarPainter old) =>
      old.ratio != ratio ||
      old.reveal != reveal ||
      old.phase != phase ||
      old.credit != credit ||
      old.debt != debt ||
      old.track != track ||
      old.rtl != rtl;
}

/// Ring version of [WavyBalanceBar] for the insights page.
class WavyBalanceRing extends StatelessWidget {
  const WavyBalanceRing({
    super.key,
    required this.credit,
    required this.debt,
    required this.child,
    this.size = 260,
  });

  final double credit;
  final double debt;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = LedgerColors.of(context);
    return SizedBox.square(
      dimension: size,
      child: SpringValue(
        from: 0,
        value: 1,
        spring: Springs.expressiveSlowSpatial,
        delay: const Duration(milliseconds: 80),
        child: Center(
          child: Padding(padding: const EdgeInsets.all(48), child: child),
        ),
        builder: (context, t, child) => CustomPaint(
          painter: _WavyRingPainter(
            credit: credit,
            debt: debt,
            progress: t,
            creditColor: colors.credit,
            debtColor: colors.debt,
            track: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _WavyRingPainter extends CustomPainter {
  _WavyRingPainter({
    required this.credit,
    required this.debt,
    required this.progress,
    required this.creditColor,
    required this.debtColor,
    required this.track,
  });

  static const double _stroke = 16;
  static const int _waves = 18;

  final double credit;
  final double debt;
  final double progress;
  final Color creditColor;
  final Color debtColor;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - _stroke / 2 - 7;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _stroke;

    final total = credit + debt;
    if (total <= 0) {
      canvas.drawCircle(center, radius, paint..color = track);
      return;
    }

    final shown = progress.clamp(0.0, 1.0);
    final both = credit > 0 && debt > 0;
    final gap = both ? (_stroke + 5) / radius : 0.0;
    final sweep = 2 * math.pi - gap * 2;
    final spin = -math.pi / 2 + (1 - progress) * -math.pi * 0.7;

    void arc(double from, double length, Color color, bool wavy) {
      if (length <= 0.005) return;
      final closed = !both && shown >= 1;
      final path = Path();
      final steps = math.max(8, (length * 60).round());
      for (var i = 0; i <= steps; i++) {
        final a = from + length * i / steps;
        final edge = closed
            ? 1.0
            : (math.min(a - from, from + length - a) / 0.16).clamp(0.0, 1.0);
        final r =
            radius + (wavy ? math.sin(a * _waves) * 5.5 * edge * progress : 0);
        final p = center + Offset(math.cos(a), math.sin(a)) * r;
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint..color = color);
    }

    final creditSweep = sweep * credit / total;
    arc(spin, creditSweep * shown, creditColor, credit >= debt);
    arc(
      spin + creditSweep + gap,
      sweep * debt / total * shown,
      debtColor,
      debt > credit,
    );
  }

  @override
  bool shouldRepaint(covariant _WavyRingPainter old) =>
      old.credit != credit ||
      old.debt != debt ||
      old.progress != progress ||
      old.creditColor != creditColor ||
      old.debtColor != debtColor ||
      old.track != track;
}
