import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

/// One-shot celebration for a settled account: a badge springs in while
/// Material shapes burst out from behind it and fall away.
class Celebration extends StatefulWidget {
  const Celebration({super.key, required this.triggerCount});

  /// Plays once each time this increases.
  final int triggerCount;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didUpdateWidget(covariant Celebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount > oldWidget.triggerCount &&
        !MediaQuery.disableAnimationsOf(context)) {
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
    final scheme = Theme.of(context).colorScheme;
    final ledger = LedgerColors.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isAnimating) return const SizedBox.shrink();
          final t = _controller.value;
          final pop = Curves.elasticOut.transform((t / 0.45).clamp(0.0, 1.0));
          final leave = Curves.easeInCubic.transform(
            ((t - 0.72) / 0.22).clamp(0.0, 1.0),
          );
          return CustomPaint(
            painter: _BurstPainter(
              progress: t,
              colors: [
                scheme.primary,
                scheme.tertiary,
                scheme.primaryContainer,
                scheme.tertiaryContainer,
                ledger.credit,
                ledger.creditContainer,
              ],
            ),
            child: Align(
              alignment: const Alignment(0, -0.25),
              child: Transform.rotate(
                angle: (1 - pop) * -1.6 + leave * 0.8,
                child: Transform.scale(
                  scale: math.max(0, pop * (1 - leave)),
                  child: Container(
                    width: 148,
                    height: 148,
                    decoration: ShapeDecoration(
                      color: ledger.credit,
                      shape: MaterialShapeBorder(
                        shape: MaterialShapes.softBurst,
                      ),
                    ),
                    child: Icon(
                      Icons.done_all_rounded,
                      size: 64,
                      color: ledger.onCredit,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress, required this.colors});

  static const int _count = 46;

  static final List<Path> _paths = [
    for (final shape in [
      MaterialShapes.cookie4Sided,
      MaterialShapes.clover4Leaf,
      MaterialShapes.pill,
      MaterialShapes.sunny,
      MaterialShapes.circle,
      MaterialShapes.heart,
      MaterialShapes.diamond,
    ])
      MaterialShapeBorder(
        shape: shape,
      ).getOuterPath(Rect.fromCenter(center: Offset.zero, width: 1, height: 1)),
  ];

  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.375);
    final seconds = progress * 2.4;
    final out = 1 - math.exp(-3.4 * seconds);
    final fade = (1 - (progress - 0.7) / 0.3).clamp(0.0, 1.0);
    final random = math.Random(7);

    for (var i = 0; i < _count; i++) {
      final angle = 2 * math.pi * (i + random.nextDouble()) / _count;
      final reach = size.shortestSide * (0.3 + random.nextDouble() * 0.55);
      final extent = 14 + random.nextDouble() * 20;
      final spin = (random.nextDouble() - 0.5) * 7;
      final position =
          origin +
          Offset(math.cos(angle), math.sin(angle)) * reach * out +
          Offset(0, 95 * seconds * seconds);
      canvas
        ..save()
        ..translate(position.dx, position.dy)
        ..rotate(angle + spin * out)
        ..scale(extent * math.min(1, seconds * 7))
        ..drawPath(
          _paths[i % _paths.length],
          Paint()..color = colors[i % colors.length].withValues(alpha: fade),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.progress != progress;
}
