import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';

/// A Material shape that springs into a new outline when [shape] changes.
class MorphShape extends StatefulWidget {
  const MorphShape({
    super.key,
    required this.shape,
    required this.color,
    required this.size,
    this.turns = 0,
    this.child,
  });

  final RoundedPolygon shape;
  final Color color;
  final double size;

  /// Rotates the shape only; [child] stays upright.
  final double turns;
  final Widget? child;

  @override
  State<MorphShape> createState() => _MorphShapeState();
}

class _MorphShapeState extends State<MorphShape>
    with SingleTickerProviderStateMixin {
  late final SpringController _spring = SpringController(
    vsync: this,
    value: 1,
    spring: Springs.expressiveFastSpatial,
  );
  late RoundedPolygon _from = widget.shape;

  @override
  void didUpdateWidget(covariant MorphShape oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape == widget.shape) return;
    _from = oldWidget.shape;
    if (MediaQuery.disableAnimationsOf(context)) {
      _spring.jumpTo(1);
    } else {
      _spring.jumpTo(0);
      _spring.animateTo(1);
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Transform.rotate(
              angle: widget.turns * 6.283185307,
              child: AnimatedBuilder(
                animation: _spring.listenable,
                builder: (context, _) => DecoratedBox(
                  decoration: ShapeDecoration(
                    color: widget.color,
                    shape: ShapeBorder.lerp(
                      MaterialShapeBorder(shape: _from),
                      MaterialShapeBorder(shape: widget.shape),
                      _spring.value,
                    )!,
                  ),
                ),
              ),
            ),
          ),
          ?widget.child,
        ],
      ),
    );
  }
}

/// Color and shape identity of a contact avatar.
class AvatarStyle {
  const AvatarStyle(this.seed, this.shape);

  final Color seed;
  final RoundedPolygon shape;

  static final List<AvatarStyle> all = [
    AvatarStyle(const Color(0xFF0EA5E9), MaterialShapes.cookie9Sided),
    AvatarStyle(const Color(0xFF6366F1), MaterialShapes.clover4Leaf),
    AvatarStyle(const Color(0xFFEC4899), MaterialShapes.cookie7Sided),
    AvatarStyle(const Color(0xFFF59E0B), MaterialShapes.sunny),
    AvatarStyle(const Color(0xFF10B981), MaterialShapes.cookie6Sided),
    AvatarStyle(const Color(0xFF3B82F6), MaterialShapes.pentagon),
    AvatarStyle(const Color(0xFFA855F7), MaterialShapes.cookie4Sided),
    AvatarStyle(const Color(0xFFEA580C), MaterialShapes.gem),
  ];

  /// An index of 0 means "never chosen" in stored data, so it falls back to a
  /// style derived from the contact id.
  static int indexFor(String id, int colorIndex) =>
      (colorIndex > 0 ? colorIndex : id.hashCode.abs()) % all.length;

  /// Stored form of a picked style. Style 0 is saved as [all].length, which
  /// resolves back to 0 without colliding with "never chosen".
  static int storedIndex(int styleIndex) =>
      styleIndex == 0 ? all.length : styleIndex;

  ColorScheme tones(Brightness brightness) => AppTheme.tones(seed, brightness);
}

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.contactId,
    required this.initials,
    this.colorIndex = 0,
    this.size = 52,
    this.isPinned = false,
    this.enableHero = true,
  });

  final String contactId;
  final String initials;
  final int colorIndex;
  final double size;
  final bool isPinned;
  final bool enableHero;

  @override
  Widget build(BuildContext context) {
    final style = AvatarStyle.all[AvatarStyle.indexFor(contactId, colorIndex)];
    final tones = style.tones(Theme.of(context).brightness);
    final scheme = Theme.of(context).colorScheme;

    final shape = MorphShape(
      shape: style.shape,
      color: tones.primaryContainer,
      size: size,
      child: Text(
        initials,
        style: TextStyle(
          color: tones.onPrimaryContainer,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (enableHero)
          Hero(
            tag: 'contact_avatar_$contactId',
            child: Material(type: MaterialType.transparency, child: shape),
          )
        else
          shape,
        if (isPinned)
          PositionedDirectional(
            bottom: -2,
            end: -4,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: scheme.tertiary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.push_pin_rounded,
                size: 12,
                color: scheme.onTertiary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Tonal icon badge used in lists, sheets and headers.
class ShapeIcon extends StatelessWidget {
  const ShapeIcon({
    super.key,
    required this.icon,
    required this.color,
    required this.onColor,
    this.shape,
    this.size = 44,
    this.turns = 0,
  });

  final IconData icon;
  final Color color;
  final Color onColor;
  final RoundedPolygon? shape;
  final double size;
  final double turns;

  @override
  Widget build(BuildContext context) {
    return MorphShape(
      shape: shape ?? MaterialShapes.circle,
      color: color,
      size: size,
      turns: turns,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          icon,
          key: ValueKey(icon),
          color: onColor,
          size: size * 0.48,
        ),
      ),
    );
  }
}

/// Illustrated empty state. Tapping the shape cycles through the shape set.
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> {
  static final List<RoundedPolygon> _shapes = [
    MaterialShapes.cookie12Sided,
    MaterialShapes.clover8Leaf,
    MaterialShapes.softBurst,
    MaterialShapes.flower,
  ];
  int _taps = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpringValue(
              from: 0,
              value: 1,
              spring: Springs.expressiveSlowSpatial,
              builder: (context, t, _) => Transform.scale(
                scale: t,
                child: SpringValue(
                  value: _taps.toDouble(),
                  spring: Springs.expressiveSlowSpatial,
                  builder: (context, spin, _) => GestureDetector(
                    onTap: () => setState(() => _taps++),
                    child: ShapeIcon(
                      icon: widget.icon,
                      shape: _shapes[_taps % _shapes.length],
                      color: scheme.primaryContainer,
                      onColor: scheme.onPrimaryContainer,
                      size: 128,
                      turns: (1 - t) * -0.5 + spin * 0.25,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Entrance(
              index: 2,
              child: Text(
                widget.title,
                textAlign: TextAlign.center,
                style: text.headlineSmallEmphasized,
              ),
            ),
            const SizedBox(height: 8),
            Entrance(
              index: 3,
              child: Text(
                widget.subtitle,
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            if (widget.actionLabel != null) ...[
              const SizedBox(height: 24),
              Entrance(
                index: 4,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    sizeVariant: ButtonSizeVariant.medium,
                  ),
                  onPressed: widget.onAction,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(widget.actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
