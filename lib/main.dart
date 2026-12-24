import 'dart:io';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'models/app_preferences.dart';
import 'models/transaction.dart';
import 'screens/contact_list_screen.dart';
import 'services/database_helper.dart';
import 'services/system_accent.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable modern Android 15-17 edge-to-edge system chrome.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Google Sans Flex',
      'Vazirmatn',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  runApp(const HesabakApp());
}

class HesabakApp extends StatefulWidget {
  const HesabakApp({super.key});

  @override
  State<HesabakApp> createState() => _HesabakAppState();
}

class _HesabakAppState extends State<HesabakApp> with WidgetsBindingObserver {
  AppPreferences _preferences = const AppPreferences();
  Color? _systemAccent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPreferences();
    _loadSystemAccent();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The wallpaper may have changed while the app was in the background.
    if (state == AppLifecycleState.resumed) _loadSystemAccent();
  }

  Future<void> _loadSystemAccent() async {
    final accent = await SystemAccent.load();
    if (!mounted || accent == _systemAccent) return;
    setState(() => _systemAccent = accent);
  }

  Future<void> _loadPreferences() async {
    final prefs = await DatabaseHelper.instance.getPreferences();
    if (!mounted) return;
    setState(() {
      _preferences = prefs;
    });
  }

  Future<void> _updateThemeMode(ThemeMode mode) async {
    await DatabaseHelper.instance.setThemeMode(mode);
    if (!mounted) return;
    setState(() {
      _preferences = _preferences.copyWith(themeMode: mode);
    });
  }

  Future<void> _updateLanguageMode(AppLanguageMode mode) async {
    await DatabaseHelper.instance.setLanguageMode(mode);
    if (!mounted) return;
    setState(() {
      _preferences = _preferences.copyWith(languageMode: mode);
    });
  }

  Future<void> _updateDefaultCurrency(Currency currency) async {
    await DatabaseHelper.instance.setDefaultCurrency(currency);
    if (!mounted) return;
    setState(() {
      _preferences = _preferences.copyWith(defaultCurrency: currency);
    });
  }

  Future<void> _updateAccentColor(AppAccentColor color) async {
    await DatabaseHelper.instance.setAccentColor(color);
    if (!mounted) return;
    setState(() {
      _preferences = _preferences.copyWith(accentColor: color);
    });
  }

  Future<void> _updateUsePersianDigits(bool value) async {
    await DatabaseHelper.instance.setUsePersianDigits(value);
    if (!mounted) return;
    setState(() {
      _preferences = _preferences.copyWith(usePersianDigits: value);
    });
  }

  Locale? get _locale {
    return switch (_preferences.languageMode) {
      AppLanguageMode.system => null,
      AppLanguageMode.en => const Locale('en'),
      AppLanguageMode.fa => const Locale('fa'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'حسابک',
      debugShowCheckedModeBanner: false,
      themeMode: _preferences.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 500),
      themeAnimationCurve: Curves.easeInOutCubicEmphasized,
      locale: _locale,
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(
        _preferences.accentColor,
        systemAccent: _systemAccent,
      ),
      darkTheme: AppTheme.dark(
        _preferences.accentColor,
        systemAccent: _systemAccent,
      ),
      home: ContactListScreen(
        preferences: _preferences,
        systemAccent: _systemAccent,
        onThemeModeChanged: _updateThemeMode,
        onLanguageModeChanged: _updateLanguageMode,
        onDefaultCurrencyChanged: _updateDefaultCurrency,
        onAccentColorChanged: _updateAccentColor,
        onUsePersianDigitsChanged: _updateUsePersianDigits,
        onDatabaseRestored: _loadPreferences,
      ),
    );
  }
}
