import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_preferences.dart';

/// Colors with a fixed meaning in the ledger. They keep their hue whatever
/// accent is chosen, so green is always "owed to you" and red "you owe".
class LedgerColors extends ThemeExtension<LedgerColors> {
  const LedgerColors({
    required this.credit,
    required this.onCredit,
    required this.creditContainer,
    required this.onCreditContainer,
    required this.debt,
    required this.onDebt,
    required this.debtContainer,
    required this.onDebtContainer,
  });

  final Color credit;
  final Color onCredit;
  final Color creditContainer;
  final Color onCreditContainer;
  final Color debt;
  final Color onDebt;
  final Color debtContainer;
  final Color onDebtContainer;

  /// Google's green and red tonal palettes.
  static const LedgerColors light = LedgerColors(
    credit: Color(0xFF146C2E),
    onCredit: Color(0xFFFFFFFF),
    creditContainer: Color(0xFFC4EED0),
    onCreditContainer: Color(0xFF072711),
    debt: Color(0xFFB3261E),
    onDebt: Color(0xFFFFFFFF),
    debtContainer: Color(0xFFF9DEDC),
    onDebtContainer: Color(0xFF410E0B),
  );
  static const LedgerColors dark = LedgerColors(
    credit: Color(0xFF6DD58C),
    onCredit: Color(0xFF0A3818),
    creditContainer: Color(0xFF0F5223),
    onCreditContainer: Color(0xFFC4EED0),
    debt: Color(0xFFF2B8B5),
    onDebt: Color(0xFF601410),
    debtContainer: Color(0xFF7A1F1A),
    onDebtContainer: Color(0xFFF9DEDC),
  );

  static LedgerColors of(BuildContext context) {
    return Theme.of(context).extension<LedgerColors>() ?? light;
  }

  @override
  LedgerColors copyWith() => this;

  @override
  LedgerColors lerp(ThemeExtension<LedgerColors>? other, double t) {
    if (other is! LedgerColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return LedgerColors(
      credit: mix(credit, other.credit),
      onCredit: mix(onCredit, other.onCredit),
      creditContainer: mix(creditContainer, other.creditContainer),
      onCreditContainer: mix(onCreditContainer, other.onCreditContainer),
      debt: mix(debt, other.debt),
      onDebt: mix(onDebt, other.onDebt),
      debtContainer: mix(debtContainer, other.debtContainer),
      onDebtContainer: mix(onDebtContainer, other.onDebtContainer),
    );
  }
}

class AppTheme {
  /// Google Sans has no Arabic script, so Persian falls through to Vazirmatn.
  static const String fontFamily = 'Google Sans Flex';
  static const List<String> fontFallback = ['Vazirmatn', 'Noto Color Emoji'];

  static final Map<(Color, Brightness), ColorScheme> _schemes = {};

  /// Tonal palette for [seed], cached because generating one is not free.
  static ColorScheme tones(Color seed, Brightness brightness) {
    return _schemes.putIfAbsent((
      seed,
      brightness,
    ), () => ColorScheme.fromSeed(seedColor: seed, brightness: brightness));
  }

  static Color seedFor(AppAccentColor accent, {Color? systemAccent}) {
    return switch (accent) {
      AppAccentColor.dynamic => systemAccent ?? const Color(0xFF0B8A7E),
      AppAccentColor.emerald => const Color(0xFF0B8A7E),
      AppAccentColor.indigo => const Color(0xFF4F56D9),
      AppAccentColor.amber => const Color(0xFFE08600),
      AppAccentColor.rose => const Color(0xFFD8275A),
    };
  }

  static ThemeData light(AppAccentColor accent, {Color? systemAccent}) =>
      _build(seedFor(accent, systemAccent: systemAccent), Brightness.light);

  static ThemeData dark(AppAccentColor accent, {Color? systemAccent}) =>
      _build(seedFor(accent, systemAccent: systemAccent), Brightness.dark);

  static ThemeData _build(Color seed, Brightness brightness) {
    final scheme = tones(seed, brightness);
    const expressive = StyleVariant.material3Expressive;
    // Compact type scale: headings shrink most, while the smallest labels stay
    // above 11 so Persian text remains legible. Letter spacing is dropped
    // because it breaks the joins between Persian letters.
    final geometry = Typography.englishLike2025.apply(
      letterSpacingFactor: 0,
      fontSizeFactor: 0.88,
      fontSizeDelta: 0.7,
    );

    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      typography: Typography.material2025(
        colorScheme: scheme,
        englishLike: geometry,
        dense: geometry,
        tall: geometry,
      ),
    );
    final systemBars = brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    OutlineInputBorder field(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: side,
    );

    return base.copyWith(
      extensions: [
        if (brightness == Brightness.dark)
          LedgerColors.dark
        else
          LedgerColors.light,
      ],
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      filledButtonTheme: const FilledButtonThemeData(variant: expressive),
      textButtonTheme: const TextButtonThemeData(variant: expressive),
      outlinedButtonTheme: const OutlinedButtonThemeData(variant: expressive),
      iconButtonTheme: const IconButtonThemeData(variant: expressive),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        variant: expressive,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        systemOverlayStyle: systemBars.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 60,
        elevation: 0,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        isDense: true,
        fillColor: scheme.surfaceContainerHighest,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        border: field(BorderSide.none),
        enabledBorder: field(BorderSide.none),
        focusedBorder: field(BorderSide(color: scheme.primary, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
