import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// A single physics-driven value.
///
/// Retargeting mid-flight keeps the current velocity, so interrupted gestures
/// and rapid taps stay fluid instead of restarting a fixed-duration curve.
class SpringController {
  SpringController({
    required TickerProvider vsync,
    double value = 0,
    this.spring = _defaultSpring,
  }) : _target = value,
       _controller = AnimationController.unbounded(vsync: vsync, value: value);

  static const SpringDescription _defaultSpring = Springs.expressiveFastSpatial;

  final SpringDescription spring;
  final AnimationController _controller;
  double _target;

  Listenable get listenable => _controller;
  double get value => _controller.value;
  double get target => _target;

  void animateTo(double target, {Duration delay = Duration.zero}) {
    if (target == _target && !_controller.isAnimating) {
      if (_controller.value == target) return;
    }
    _target = target;
    _controller.animateWith(
      _DelayedSimulation(
        SpringSimulation(
          spring,
          _controller.value,
          target,
          _controller.velocity,
          snapToEnd: true,
        ),
        delay.inMicroseconds / Duration.microsecondsPerSecond,
      ),
    );
  }

  void jumpTo(double value) {
    _target = value;
    _controller.value = value;
  }

  void dispose() => _controller.dispose();
}

/// Holds the start of [inner] for [delay] seconds. Used for staggering without
/// timers, so nothing is left pending when a widget is disposed.
class _DelayedSimulation extends Simulation {
  _DelayedSimulation(this.inner, this.delay);

  final Simulation inner;
  final double delay;

  @override
  double x(double time) => inner.x(time <= delay ? 0 : time - delay);

  @override
  double dx(double time) => time <= delay ? 0 : inner.dx(time - delay);

  @override
  bool isDone(double time) => time > delay && inner.isDone(time - delay);
}

/// Implicitly springs towards [value] whenever it changes.
class SpringValue extends StatefulWidget {
  const SpringValue({
    super.key,
    required this.value,
    required this.builder,
    this.from,
    this.spring = Springs.expressiveFastSpatial,
    this.delay = Duration.zero,
    this.child,
  });

  final double value;

  /// Starting point of the entrance animation, or null to start settled.
  final double? from;
  final SpringDescription spring;

  /// Applied to the entrance animation only.
  final Duration delay;
  final Widget? child;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;

  @override
  State<SpringValue> createState() => _SpringValueState();
}

class _SpringValueState extends State<SpringValue>
    with SingleTickerProviderStateMixin {
  late final SpringController _spring;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _spring = SpringController(
      vsync: this,
      value: widget.from ?? widget.value,
      spring: widget.spring,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.from != null) _go(widget.delay);
  }

  @override
  void didUpdateWidget(covariant SpringValue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _go(Duration.zero);
  }

  void _go(Duration delay) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _spring.jumpTo(widget.value);
    } else {
      _spring.animateTo(widget.value, delay: delay);
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _spring.listenable,
      child: widget.child,
      builder: (context, child) =>
          widget.builder(context, _spring.value, child),
    );
  }
}

/// Staggered spring entrance: content rises, grows and fades into place.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 56,
  });

  final Widget child;
  final int index;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return SpringValue(
      from: 0,
      value: 1,
      spring: Springs.expressiveDefaultSpatial,
      delay: Duration(milliseconds: 38 * index.clamp(0, 9)),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: (t * 1.8).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * offset),
          child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
        ),
      ),
    );
  }
}

/// Smoothly resizes and fades a child in and out with a spring.
class SpringReveal extends StatelessWidget {
  const SpringReveal({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SpringValue(
      value: visible ? 1 : 0,
      spring: Springs.expressiveDefaultSpatial,
      child: child,
      builder: (context, t, child) {
        if (t <= 0.001 && !visible) {
          return const SizedBox(width: double.infinity);
        }
        return ClipRect(
          clipper: const _HorizontalOverflowClipper(),
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t.clamp(0.0, 1.2),
            child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
          ),
        );
      },
    );
  }
}

class _HorizontalOverflowClipper extends CustomClipper<Rect> {
  const _HorizontalOverflowClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, 0, size.width + 40, size.height);

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}

/// Container transform: the tapped card grows into the next screen, and
/// shrinks back into the list when it is popped.
class ContainerTransformRoute<T> extends PageRouteBuilder<T> {
  ContainerTransformRoute({
    required WidgetBuilder builder,
    required Rect source,
    required Color sourceColor,
    double sourceRadius = 28,
  }) : super(
         transitionDuration: const Duration(milliseconds: 520),
         reverseTransitionDuration: const Duration(milliseconds: 380),
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, _, child) {
           final surface = Theme.of(context).colorScheme.surface;
           final scrim = Theme.of(context).colorScheme.scrim;
           return LayoutBuilder(
             builder: (context, constraints) {
               final full = Offset.zero & constraints.biggest;
               return AnimatedBuilder(
                 animation: animation,
                 child: child,
                 builder: (context, child) {
                   final linear = animation.value;
                   final t =
                       (animation.status == AnimationStatus.reverse
                               ? Curves.easeInOutCubicEmphasized.flipped
                               : Curves.easeInOutCubicEmphasized)
                           .transform(linear);
                   final rect = Rect.lerp(source, full, t)!;
                   final fade = ((linear - 0.12) / 0.38)
                       .clamp(0.0, 1.0)
                       .toDouble();
                   return Stack(
                     children: [
                       Positioned.fill(
                         child: IgnorePointer(
                           child: ColoredBox(
                             color: scrim.withValues(alpha: 0.32 * t),
                           ),
                         ),
                       ),
                       Positioned.fromRect(
                         rect: rect,
                         child: ClipRRect(
                           borderRadius: BorderRadius.circular(
                             sourceRadius * (1 - t),
                           ),
                           child: ColoredBox(
                             color: Color.lerp(sourceColor, surface, fade)!,
                             child: OverflowBox(
                               alignment: Alignment.topCenter,
                               minWidth: full.width,
                               maxWidth: full.width,
                               minHeight: full.height,
                               maxHeight: full.height,
                               child: Opacity(opacity: fade, child: child),
                             ),
                           ),
                         ),
                       ),
                     ],
                   );
                 },
               );
             },
           );
         },
       );
}
