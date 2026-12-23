import 'package:material_ui/material_ui.dart';
import 'transaction.dart';

enum AppLanguageMode { system, en, fa }

enum AppAccentColor { emerald, indigo, amber, rose }

class AppPreferences {
  final ThemeMode themeMode;
  final AppLanguageMode languageMode;
  final Currency defaultCurrency;
  final AppAccentColor accentColor;
  final bool usePersianDigits;

  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.languageMode = AppLanguageMode.system,
    this.defaultCurrency = Currency.toman,
    this.accentColor = AppAccentColor.emerald,
    this.usePersianDigits = false,
  });

  AppPreferences copyWith({
    ThemeMode? themeMode,
    AppLanguageMode? languageMode,
    Currency? defaultCurrency,
    AppAccentColor? accentColor,
    bool? usePersianDigits,
  }) {
    return AppPreferences(
      themeMode: themeMode ?? this.themeMode,
      languageMode: languageMode ?? this.languageMode,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      accentColor: accentColor ?? this.accentColor,
      usePersianDigits: usePersianDigits ?? this.usePersianDigits,
    );
  }
}
