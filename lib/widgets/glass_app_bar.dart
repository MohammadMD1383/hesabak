import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final bool centerTitle;
  final List<Widget>? actions;
  final Widget? leading;
  final double? leadingWidth;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;
  final double blurSigma;
  final double toolbarHeight;

  const GlassAppBar({
    super.key,
    this.title,
    this.centerTitle = false,
    this.actions,
    this.leading,
    this.leadingWidth,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.blurSigma = 22,
    this.toolbarHeight = kToolbarHeight + 4,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);

    return AppBar(
      title: title,
      centerTitle: centerTitle,
      actions: actions,
      leading: leading,
      leadingWidth: leadingWidth,
      automaticallyImplyLeading: automaticallyImplyLeading,
      toolbarHeight: toolbarHeight,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: bottom,
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            decoration: BoxDecoration(
              color: palette.surfaceGlass,
              border: Border(
                bottom: BorderSide(color: palette.hairline, width: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize {
    final bottomHeight = bottom?.preferredSize.height ?? 0;
    return Size.fromHeight(toolbarHeight + bottomHeight);
  }
}
