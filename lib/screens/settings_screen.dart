import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import '../models/app_preferences.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../utils/app_text.dart';
import '../widgets/button_group.dart';
import '../widgets/segmented_list.dart';
import '../widgets/shapes.dart';

class SettingsScreen extends StatefulWidget {
  final AppPreferences? initialPreferences;

  /// Material You wallpaper color, or null where Android does not provide one.
  final Color? systemAccent;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final Future<void> Function(AppLanguageMode mode)? onLanguageModeChanged;
  final Future<void> Function(Currency currency)? onDefaultCurrencyChanged;
  final Future<void> Function(AppAccentColor color)? onAccentColorChanged;
  final Future<void> Function(bool value)? onUsePersianDigitsChanged;
  final Future<void> Function()? onDatabaseRestored;

  const SettingsScreen({
    super.key,
    this.initialPreferences,
    this.systemAccent,
    this.onThemeModeChanged,
    this.onLanguageModeChanged,
    this.onDefaultCurrencyChanged,
    this.onAccentColorChanged,
    this.onUsePersianDigitsChanged,
    this.onDatabaseRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppPreferences _prefs;
  bool _isLoading = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _prefs = widget.initialPreferences ?? const AppPreferences();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final loaded = await DatabaseHelper.instance.getPreferences();
    if (!mounted) return;
    setState(() {
      _prefs = loaded;
      _isLoading = false;
    });
  }

  Future<void> _updateThemeMode(ThemeMode mode) async {
    setState(() => _prefs = _prefs.copyWith(themeMode: mode));
    if (widget.onThemeModeChanged != null) {
      await widget.onThemeModeChanged!(mode);
    } else {
      await DatabaseHelper.instance.setThemeMode(mode);
    }
  }

  Future<void> _updateLanguageMode(AppLanguageMode mode) async {
    setState(() => _prefs = _prefs.copyWith(languageMode: mode));
    if (widget.onLanguageModeChanged != null) {
      await widget.onLanguageModeChanged!(mode);
    } else {
      await DatabaseHelper.instance.setLanguageMode(mode);
    }
  }

  Future<void> _updateDefaultCurrency(Currency currency) async {
    setState(() => _prefs = _prefs.copyWith(defaultCurrency: currency));
    if (widget.onDefaultCurrencyChanged != null) {
      await widget.onDefaultCurrencyChanged!(currency);
    } else {
      await DatabaseHelper.instance.setDefaultCurrency(currency);
    }
  }

  Future<void> _updateAccentColor(AppAccentColor accent) async {
    HapticFeedback.selectionClick();
    setState(() => _prefs = _prefs.copyWith(accentColor: accent));
    if (widget.onAccentColorChanged != null) {
      await widget.onAccentColorChanged!(accent);
    } else {
      await DatabaseHelper.instance.setAccentColor(accent);
    }
  }

  Future<void> _updateUsePersianDigits(bool value) async {
    HapticFeedback.selectionClick();
    setState(() => _prefs = _prefs.copyWith(usePersianDigits: value));
    if (widget.onUsePersianDigitsChanged != null) {
      await widget.onUsePersianDigitsChanged!(value);
    } else {
      await DatabaseHelper.instance.setUsePersianDigits(value);
    }
  }

  Future<void> _exportData() async {
    setState(() => _isBusy = true);
    try {
      final suggestedPath = await DatabaseHelper.instance
          .getSuggestedBackupPath();
      final bytes = await DatabaseHelper.instance.exportDatabaseBytes();
      if (!mounted) return;

      final savedUri = await FilePicker.saveFile(
        dialogTitle: AppText.t(
          context,
          'ذخیره فایل پشتیبان',
          'Save Backup File',
        ),
        fileName: p.basename(suggestedPath),
        bytes: bytes,
      );

      if (savedUri == null) return;

      // On desktop platforms, saveFile returns the selected file URI without writing bytes itself.
      if (!Platform.isAndroid && !Platform.isIOS) {
        final targetPath = savedUri.scheme == 'file'
            ? savedUri.toFilePath()
            : savedUri.toString();
        final file = File(targetPath);
        if (!await file.exists() || await file.length() == 0) {
          await file.writeAsBytes(bytes, flush: true);
        }
      }

      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'فایل پشتیبان با موفقیت ذخیره شد',
              'Backup saved successfully',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(context, 'خطا در خروجی گرفتن', 'Export failed'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importData() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: AppText.t(
        context,
        'انتخاب فایل پشتیبان',
        'Choose Backup File',
      ),
      type: FileType.custom,
      allowedExtensions: const ['db'],
    );
    if (picked == null || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: AppText.direction(context),
        child: AlertDialog(
          title: Text(AppText.t(context, 'تایید بازیابی', 'Confirm Restore')),
          content: Text(
            AppText.t(
              context,
              'تمامی داده‌های فعلی با فایل پشتیبان جایگزین خواهند شد. آیا ادامه می‌دهید؟',
              'All current data will be replaced with this backup file. Continue?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppText.t(context, 'انصراف', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(AppText.t(context, 'بازیابی', 'Restore')),
            ),
          ],
        ),
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final bytes = await picked.readAsBytes();
      await DatabaseHelper.instance.importDatabaseBytes(bytes);
      await widget.onDatabaseRestored?.call();
      await _loadSettings();
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'بازیابی با موفقیت انجام شد و داده‌ها بارگذاری شدند',
              'Backup restored and reloaded successfully',
            ),
          ),
        ),
      );
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'فایل انتخاب‌شده یک پشتیبان معتبر حسابک نیست',
              'Selected file is not a valid Hesabak backup',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(context, 'خطا در بازیابی پشتیبان', 'Restore failed'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: LoadingIndicator.contained());
    }
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ledger = LedgerColors.of(context);
    final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 20,
            16,
            32,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                AppText.t(context, 'تنظیمات', 'Settings'),
                style: text.headlineMediumEmphasized?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 24),
            SectionLabel(AppText.t(context, 'ظاهر و شخصی‌سازی', 'Appearance')),
            Entrance(
              child: ListSegment(
                last: false,
                child: _Field(
                  label: AppText.t(context, 'رنگ تم', 'Accent Color'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final accent in AppAccentColor.values)
                        if (accent != AppAccentColor.dynamic ||
                            widget.systemAccent != null ||
                            _prefs.accentColor == accent)
                          Expanded(
                            child: _AccentSwatch(
                              label: _accentLabel(accent),
                              seed: AppTheme.seedFor(
                                accent,
                                systemAccent: widget.systemAccent,
                              ),
                              selected: _prefs.accentColor == accent,
                              onTap: () => _updateAccentColor(accent),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
            Entrance(
              index: 1,
              child: ListSegment(
                first: false,
                child: _Field(
                  label: AppText.t(context, 'حالت نمایش', 'Theme'),
                  child: ConnectedButtonGroup<ThemeMode>(
                    selected: _prefs.themeMode,
                    onChanged: _updateThemeMode,
                    options: [
                      ButtonGroupOption(
                        value: ThemeMode.system,
                        label: AppText.t(context, 'سیستم', 'System'),
                        icon: Icons.brightness_auto_rounded,
                      ),
                      ButtonGroupOption(
                        value: ThemeMode.light,
                        label: AppText.t(context, 'روشن', 'Light'),
                        icon: Icons.light_mode_rounded,
                      ),
                      ButtonGroupOption(
                        value: ThemeMode.dark,
                        label: AppText.t(context, 'تاریک', 'Dark'),
                        icon: Icons.dark_mode_rounded,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            SectionLabel(
              AppText.t(context, 'زبان و واحد پول', 'Language & Currency'),
            ),
            Entrance(
              index: 2,
              child: ListSegment(
                last: false,
                child: _Field(
                  label: AppText.t(context, 'زبان برنامه', 'App Language'),
                  child: ConnectedButtonGroup<AppLanguageMode>(
                    selected: _prefs.languageMode,
                    onChanged: _updateLanguageMode,
                    options: [
                      ButtonGroupOption(
                        value: AppLanguageMode.system,
                        label: AppText.t(context, 'سیستم', 'System'),
                      ),
                      const ButtonGroupOption(
                        value: AppLanguageMode.fa,
                        label: 'فارسی',
                      ),
                      const ButtonGroupOption(
                        value: AppLanguageMode.en,
                        label: 'English',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Entrance(
              index: 3,
              child: ListSegment(
                first: false,
                last: false,
                child: _Field(
                  label: AppText.t(
                    context,
                    'واحد پول پیش‌فرض',
                    'Default Currency',
                  ),
                  child: ConnectedButtonGroup<Currency>(
                    selected: _prefs.defaultCurrency,
                    onChanged: _updateDefaultCurrency,
                    options: [
                      ButtonGroupOption(
                        value: Currency.toman,
                        label: AppText.t(context, 'تومان', 'Toman'),
                      ),
                      ButtonGroupOption(
                        value: Currency.rial,
                        label: AppText.t(context, 'ریال', 'Rial'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Entrance(
              index: 4,
              child: ListSegment(
                first: false,
                onTap: (_) => _updateUsePersianDigits(!_prefs.usePersianDigits),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppText.t(
                              context,
                              'نمایش اعداد فارسی (۱۲۳)',
                              'Persian Numerals (۱۲۳)',
                            ),
                            style: text.titleMedium,
                          ),
                          Text(
                            AppText.t(
                              context,
                              'در حالت فارسی اعداد با ارقام فارسی نمایش داده می‌شوند',
                              'Render digits in Persian format when Persian is active',
                            ),
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Switch(
                      value: _prefs.usePersianDigits,
                      onChanged: _updateUsePersianDigits,
                      thumbIcon: WidgetStateProperty.resolveWith(
                        (states) => Icon(
                          states.contains(WidgetState.selected)
                              ? Icons.check_rounded
                              : Icons.close_rounded,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            SectionLabel(
              AppText.t(context, 'پشتیبان‌گیری و بازیابی', 'Backup & Restore'),
            ),
            Entrance(
              index: 5,
              child: _BackupTile(
                first: true,
                icon: Icons.download_rounded,
                shape: MaterialShapes.cookie9Sided,
                color: ledger.creditContainer,
                onColor: ledger.onCreditContainer,
                title: AppText.t(
                  context,
                  'خروجی گرفتن (Backup)',
                  'Export Backup',
                ),
                subtitle: AppText.t(
                  context,
                  'ذخیره فایل دیتابیس در حافظه دستگاه',
                  'Save your database file to this device',
                ),
                onTap: _isBusy ? null : _exportData,
              ),
            ),
            Entrance(
              index: 6,
              child: _BackupTile(
                first: false,
                icon: Icons.upload_rounded,
                shape: MaterialShapes.clover4Leaf,
                color: scheme.tertiaryContainer,
                onColor: scheme.onTertiaryContainer,
                title: AppText.t(context, 'بازیابی (Restore)', 'Import Backup'),
                subtitle: AppText.t(
                  context,
                  'بازگردانی اطلاعات از فایل پشتیبان (.db)',
                  'Restore data instantly from a .db backup',
                ),
                onTap: _isBusy ? null : _importData,
              ),
            ),
            if (_isBusy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(child: LoadingIndicator.contained()),
              ),
            const SizedBox(height: 28),
            Entrance(
              index: 7,
              child: ListSegment(
                color: scheme.primaryContainer,
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    MorphShape(
                      shape: MaterialShapes.cookie12Sided,
                      color: scheme.surface,
                      size: 64,
                      child: Image.asset('assets/app_icon.png', width: 36),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppText.t(context, 'حسابک، نسخه ۳', 'Hesabak 3.0'),
                            style: text.titleMediumEmphasized?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            AppText.t(
                              context,
                              'کاملاً آفلاین. داده‌های شما فقط روی دستگاه خودتان می‌ماند.',
                              'Fully offline. Your data stays on your device.',
                            ),
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _accentLabel(AppAccentColor accent) => switch (accent) {
    AppAccentColor.dynamic => AppText.t(context, 'پویا', 'Dynamic'),
    AppAccentColor.emerald => AppText.t(context, 'زمردی', 'Emerald'),
    AppAccentColor.indigo => AppText.t(context, 'نیلی', 'Indigo'),
    AppAccentColor.amber => AppText.t(context, 'کهربایی', 'Amber'),
    AppAccentColor.rose => AppText.t(context, 'یاقوتی', 'Rose'),
  };
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

/// Palette preview: three tones of the accent, cut to a circle that turns into
/// a cookie when selected.
class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.label,
    required this.seed,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color seed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tones = AppTheme.tones(seed, theme.brightness);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            SpringValue(
              value: selected ? 1 : 0,
              spring: Springs.expressiveDefaultSpatial,
              builder: (context, t, _) => Transform.scale(
                scale: 0.88 + 0.12 * t,
                child: SizedBox.square(
                  dimension: 58,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: ClipPath(
                          clipper: ShapeBorderClipper(
                            shape: ShapeBorder.lerp(
                              MaterialShapeBorder(shape: MaterialShapes.circle),
                              MaterialShapeBorder(
                                shape: MaterialShapes.cookie9Sided,
                              ),
                              t,
                            )!,
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: ColoredBox(
                                  color: tones.primary,
                                  child: const SizedBox.expand(),
                                ),
                              ),
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: ColoredBox(
                                        color: tones.primaryContainer,
                                      ),
                                    ),
                                    Expanded(
                                      child: ColoredBox(color: tones.tertiary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: t < 0 ? 0 : t,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: tones.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: tones.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: selected
                  ? theme.textTheme.labelMediumEmphasized
                  : theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupTile extends StatelessWidget {
  const _BackupTile({
    required this.first,
    required this.icon,
    required this.shape,
    required this.color,
    required this.onColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool first;
  final IconData icon;
  final RoundedPolygon shape;
  final Color color;
  final Color onColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: onTap == null ? 0.5 : 1,
      child: ListSegment(
        first: first,
        last: !first,
        onTap: onTap == null ? null : (_) => onTap!(),
        child: Row(
          children: [
            ShapeIcon(
              icon: icon,
              shape: shape,
              color: color,
              onColor: onColor,
              size: 52,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium),
                  Text(
                    subtitle,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
