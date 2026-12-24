import 'package:material_ui/material_ui.dart';
import '../theme/motion.dart';

/// One row of a segmented list. Rows sit 3dp apart, share large outer corners,
/// and round off on their own while pressed.
class ListSegment extends StatefulWidget {
  const ListSegment({
    super.key,
    required this.child,
    this.first = true,
    this.last = true,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.onTap,
    this.onLongPress,
  });

  static const double outerRadius = 20;
  static const double _innerRadius = 5;

  final Widget child;
  final bool first;
  final bool last;
  final Color? color;
  final EdgeInsetsGeometry padding;

  /// Receives this row's position on screen, for container transforms.
  final ValueChanged<Rect>? onTap;
  final VoidCallback? onLongPress;

  @override
  State<ListSegment> createState() => _ListSegmentState();
}

class _ListSegmentState extends State<ListSegment> {
  bool _pressed = false;

  void _handleTap() {
    final box = context.findRenderObject()! as RenderBox;
    final bounds = box.localToGlobal(Offset.zero) & box.size;
    widget.onTap!(bounds);
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ?? Theme.of(context).colorScheme.surfaceContainer;
    return Padding(
      padding: EdgeInsets.only(bottom: widget.last ? 0 : 3),
      child: SpringValue(
        value: widget.first ? 1 : 0,
        builder: (context, top, _) => SpringValue(
          value: widget.last ? 1 : 0,
          builder: (context, bottom, _) => SpringValue(
            value: _pressed ? 1 : 0,
            child: Padding(padding: widget.padding, child: widget.child),
            builder: (context, press, child) {
              Radius radius(double outer) {
                const inner = ListSegment._innerRadius;
                const span = ListSegment.outerRadius - inner;
                final amount = outer > press ? outer : press;
                return Radius.circular(
                  (inner + span * amount).clamp(0.0, 40.0),
                );
              }

              final shape = RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: radius(top),
                  bottom: radius(bottom),
                ),
              );
              return Material(
                color: color,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onTap == null ? null : _handleTap,
                  onLongPress: widget.onLongPress,
                  onHighlightChanged: (v) => setState(() => _pressed = v),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Section label above a segmented list.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmallEmphasized?.copyWith(
          color: color ?? Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
