import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_preferences.dart';

class AccentSpec {
  final Color primaryLight;
  final Color primaryDark;
  final Color secondaryLight;
  final Color secondaryDark;
  final List<Color> heroLight;
  final List<Color> heroDark;

  const AccentSpec({
    required this.primaryLight,
    required this.primaryDark,
    required this.secondaryLight,
    required this.secondaryDark,
    required this.heroLight,
    required this.heroDark,
  });

  static AccentSpec of(AppAccentColor accent) {
    return switch (accent) {
      AppAccentColor.emerald => const AccentSpec(
          primaryLight: Color(0xFF0D9488),
          primaryDark: Color(0xFF2DD4BF),
          secondaryLight: Color(0xFF059669),
          secondaryDark: Color(0xFF34D399),
          heroLight: [Color(0xFF0B3B3A), Color(0xFF0E5E5A), Color(0xFF0F766E)],
          heroDark: [Color(0xFF092226), Color(0xFF0D383B), Color(0xFF134E4A)],
        ),
      AppAccentColor.indigo => const AccentSpec(
          primaryLight: Color(0xFF4F46E5),
          primaryDark: Color(0xFF818CF8),
          secondaryLight: Color(0xFF7C3AED),
          secondaryDark: Color(0xFFA78BFA),
          heroLight: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
          heroDark: [Color(0xFF12122B), Color(0xFF1E1B4B), Color(0xFF2E2A6E)],
        ),
      AppAccentColor.amber => const AccentSpec(
          primaryLight: Color(0xFFD97706),
          primaryDark: Color(0xFFFBBF24),
          secondaryLight: Color(0xFFEA580C),
          secondaryDark: Color(0xFFFB923C),
          heroLight: [Color(0xFF451A03), Color(0xFF78350F), Color(0xFFB45309)],
          heroDark: [Color(0xFF231105), Color(0xFF422006), Color(0xFF6B3209)],
        ),
      AppAccentColor.rose => const AccentSpec(
          primaryLight: Color(0xFFE11D48),
          primaryDark: Color(0xFFFB7185),
          secondaryLight: Color(0xFFDB2777),
          secondaryDark: Color(0xFFF472B6),
          heroLight: [Color(0xFF4C0519), Color(0xFF881337), Color(0xFFBE123C)],
          heroDark: [Color(0xFF260611), Color(0xFF4C0519), Color(0xFF7A1030)],
        ),
    };
  }
}

class HesabakPalette extends ThemeExtension<HesabakPalette> {
  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceGlass;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color credit;
  final Color creditSoft;
  final Color creditBorder;
  final Color debt;
  final Color debtSoft;
  final Color debtBorder;
  final Color event;
  final Color eventSoft;
  final Color eventBorder;
  final Color accent;
  final Color accentSecondary;
  final List<Color> heroGradient;

  const HesabakPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceGlass,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.credit,
    required this.creditSoft,
    required this.creditBorder,
    required this.debt,
    required this.debtSoft,
    required this.debtBorder,
    required this.event,
    required this.eventSoft,
    required this.eventBorder,
    required this.accent,
    required this.accentSecondary,
    required this.heroGradient,
  });

  static const List<List<Color>> avatarGradients = [
    [Color(0xFF0EA5E9), Color(0xFF0D9488)],
    [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    [Color(0xFFEC4899), Color(0xFFF43F5E)],
    [Color(0xFFF59E0B), Color(0xFFEA580C)],
    [Color(0xFF10B981), Color(0xFF059669)],
    [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
    [Color(0xFFA855F7), Color(0xFFD946EF)],
    [Color(0xFF14B8A6), Color(0xFF0284C7)],
  ];

  static List<Color> avatarGradientFor(String id, int colorIndex) {
    final idx = colorIndex > 0
        ? (colorIndex % avatarGradients.length)
        : (id.hashCode.abs() % avatarGradients.length);
    return avatarGradients[idx];
  }

  static HesabakPalette of(BuildContext context) {
    return Theme.of(context).extension<HesabakPalette>() ??
        AppTheme.lightPalette(AppAccentColor.emerald);
  }

  @override
  HesabakPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceGlass,
    Color? hairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? credit,
    Color? creditSoft,
    Color? creditBorder,
    Color? debt,
    Color? debtSoft,
    Color? debtBorder,
    Color? event,
    Color? eventSoft,
    Color? eventBorder,
    Color? accent,
    Color? accentSecondary,
    List<Color>? heroGradient,
  }) {
    return HesabakPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceGlass: surfaceGlass ?? this.surfaceGlass,
      hairline: hairline ?? this.hairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      credit: credit ?? this.credit,
      creditSoft: creditSoft ?? this.creditSoft,
      creditBorder: creditBorder ?? this.creditBorder,
      debt: debt ?? this.debt,
      debtSoft: debtSoft ?? this.debtSoft,
      debtBorder: debtBorder ?? this.debtBorder,
      event: event ?? this.event,
      eventSoft: eventSoft ?? this.eventSoft,
      eventBorder: eventBorder ?? this.eventBorder,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      heroGradient: heroGradient ?? this.heroGradient,
    );
  }

  @override
  HesabakPalette lerp(ThemeExtension<HesabakPalette>? other, double t) {
    if (other is! HesabakPalette) return this;
    return HesabakPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      credit: Color.lerp(credit, other.credit, t)!,
      creditSoft: Color.lerp(creditSoft, other.creditSoft, t)!,
      creditBorder: Color.lerp(creditBorder, other.creditBorder, t)!,
      debt: Color.lerp(debt, other.debt, t)!,
      debtSoft: Color.lerp(debtSoft, other.debtSoft, t)!,
      debtBorder: Color.lerp(debtBorder, other.debtBorder, t)!,
      event: Color.lerp(event, other.event, t)!,
      eventSoft: Color.lerp(eventSoft, other.eventSoft, t)!,
      eventBorder: Color.lerp(eventBorder, other.eventBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      heroGradient: List.generate(
        heroGradient.length,
        (i) => Color.lerp(heroGradient[i], other.heroGradient[i], t)!,
      ),
    );
  }
}

class AppTheme {
  static const String fontFamily = 'Vazirmatn';

  static HesabakPalette lightPalette(AppAccentColor accentColor) {
    final spec = AccentSpec.of(accentColor);
    return HesabakPalette(
      canvas: const Color(0xFFF3F6F9),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFF8FAFC),
      surfaceGlass: const Color(0xD9FFFFFF),
      hairline: const Color(0x140F172A),
      textPrimary: const Color(0xFF0F172A),
      textSecondary: const Color(0xFF475569),
      textMuted: const Color(0xFF94A3B8),
      credit: const Color(0xFF059669),
      creditSoft: const Color(0xFFECFDF5),
      creditBorder: const Color(0xFFA7F3D0),
      debt: const Color(0xFFE11D48),
      debtSoft: const Color(0xFFFFF1F2),
      debtBorder: const Color(0xFFFECDD3),
      event: const Color(0xFF4F46E5),
      eventSoft: const Color(0xFFEEF2FF),
      eventBorder: const Color(0xFFC7D2FE),
      accent: spec.primaryLight,
      accentSecondary: spec.secondaryLight,
      heroGradient: spec.heroLight,
    );
  }

  static HesabakPalette darkPalette(AppAccentColor accentColor) {
    final spec = AccentSpec.of(accentColor);
    return HesabakPalette(
      canvas: const Color(0xFF080C14),
      surface: const Color(0xFF111827),
      surfaceElevated: const Color(0xFF182234),
      surfaceGlass: const Color(0xCC111827),
      hairline: const Color(0x1AFFFFFF),
      textPrimary: const Color(0xFFF8FAFC),
      textSecondary: const Color(0xFF94A3B8),
      textMuted: const Color(0xFF64748B),
      credit: const Color(0xFF34D399),
      creditSoft: const Color(0xFF0D2B24),
      creditBorder: const Color(0xFF174E3E),
      debt: const Color(0xFFFB7185),
      debtSoft: const Color(0xFF2D121B),
      debtBorder: const Color(0xFF5A1D30),
      event: const Color(0xFF818CF8),
      eventSoft: const Color(0xFF1B1E3D),
      eventBorder: const Color(0xFF31366F),
      accent: spec.primaryDark,
      accentSecondary: spec.secondaryDark,
      heroGradient: spec.heroDark,
    );
  }

  static ThemeData light(AppAccentColor accentColor) {
    final palette = lightPalette(accentColor);
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.accent,
      brightness: Brightness.light,
      surface: palette.surface,
      primary: palette.accent,
      secondary: palette.accentSecondary,
      error: palette.debt,
    );

    return _buildTheme(
      brightness: Brightness.light,
      scheme: scheme,
      palette: palette,
    );
  }

  static ThemeData dark(AppAccentColor accentColor) {
    final palette = darkPalette(accentColor);
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.accent,
      brightness: Brightness.dark,
      surface: palette.surface,
      primary: palette.accent,
      secondary: palette.accentSecondary,
      error: palette.debt,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      scheme: scheme,
      palette: palette,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required HesabakPalette palette,
  }) {
    final isDark = brightness == Brightness.dark;
    final baseTextTheme = ThemeData(
      brightness: brightness,
      fontFamily: fontFamily,
    ).textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.canvas,
      cardColor: palette.surface,
      dividerColor: palette.hairline,
      extensions: [palette],
      textTheme: baseTextTheme.apply(
        fontFamily: fontFamily,
        bodyColor: palette.textPrimary,
        displayColor: palette.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: palette.textPrimary,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: palette.textMuted,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.accent, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: isDark ? const Color(0xFF041315) : Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.textSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: palette.hairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}

class HesabakRoute<T> extends PageRouteBuilder<T> {
  HesabakRoute({
    required WidgetBuilder builder,
    bool isRtl = false,
  }) : super(
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            final beginOffset = Offset(isRtl ? -0.06 : 0.06, 0);
            return FadeTransition(
              opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}
