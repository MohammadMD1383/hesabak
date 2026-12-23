import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import '../models/app_preferences.dart';
import '../models/transaction.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../utils/app_text.dart';
import '../widgets/animated_widgets.dart';
import '../widgets/glass_app_bar.dart';

class SettingsScreen extends StatefulWidget {
  final AppPreferences? initialPreferences;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final Future<void> Function(AppLanguageMode mode)? onLanguageModeChanged;
  final Future<void> Function(Currency currency)? onDefaultCurrencyChanged;
  final Future<void> Function(AppAccentColor color)? onAccentColorChanged;
  final Future<void> Function(bool value)? onUsePersianDigitsChanged;
  final Future<void> Function()? onDatabaseRestored;

  const SettingsScreen({
    super.key,
    this.initialPreferences,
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
      final suggestedPath =
          await DatabaseHelper.instance.getSuggestedBackupPath();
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
            ElevatedButton(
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
    final palette = HesabakPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: AppText.direction(context),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: GlassAppBar(
          title: Text(AppText.t(context, 'تنظیمات', 'Settings')),
          centerTitle: true,
        ),
        body: AmbientCanvas(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        MediaQuery.of(context).padding.top +
                            kToolbarHeight +
                            20,
                        16,
                        MediaQuery.of(context).padding.bottom + 32,
                      ),
                      children: [
                        StaggeredEntrance(
                          index: 0,
                          child: _SettingsCard(
                            icon: Icons.palette_rounded,
                            title: AppText.t(
                              context,
                              'ظاهر و شخصی‌سازی',
                              'Appearance',
                            ),
                            children: [
                              _FieldLabel(
                                text: AppText.t(context, 'حالت نمایش', 'Theme'),
                              ),
                              const SizedBox(height: 8),
                              AnimatedSegmentedControl<ThemeMode>(
                                selected: _prefs.themeMode,
                                onChanged: _updateThemeMode,
                                options: [
                                  SegmentOption(
                                    value: ThemeMode.system,
                                    label: AppText.t(context, 'سیستم', 'System'),
                                    icon: Icons.brightness_auto_rounded,
                                  ),
                                  SegmentOption(
                                    value: ThemeMode.light,
                                    label: AppText.t(context, 'روشن', 'Light'),
                                    icon: Icons.light_mode_rounded,
                                  ),
                                  SegmentOption(
                                    value: ThemeMode.dark,
                                    label: AppText.t(context, 'تاریک', 'Dark'),
                                    icon: Icons.dark_mode_rounded,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _FieldLabel(
                                text: AppText.t(context, 'رنگ تم', 'Accent Color'),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: AppAccentColor.values.map((accent) {
                                  final spec = AccentSpec.of(accent);
                                  final color = isDark
                                      ? spec.primaryDark
                                      : spec.primaryLight;
                                  final selected =
                                      _prefs.accentColor == accent;
                                  final label = switch (accent) {
                                    AppAccentColor.emerald =>
                                      AppText.t(context, 'زمردی', 'Emerald'),
                                    AppAccentColor.indigo =>
                                      AppText.t(context, 'نیلی', 'Indigo'),
                                    AppAccentColor.amber =>
                                      AppText.t(context, 'کهربایی', 'Amber'),
                                    AppAccentColor.rose =>
                                      AppText.t(context, 'یاقوتی', 'Rose'),
                                  };
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: BouncyTap(
                                        onTap: () => _updateAccentColor(accent),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 240,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? color.withValues(alpha: 0.14)
                                                : palette.surfaceElevated,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: selected
                                                  ? color
                                                  : palette.hairline,
                                              width: selected ? 1.6 : 1,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 240,
                                                ),
                                                width: 26,
                                                height: 26,
                                                decoration: BoxDecoration(
                                                  color: color,
                                                  shape: BoxShape.circle,
                                                  boxShadow: selected
                                                      ? [
                                                          BoxShadow(
                                                            color: color
                                                                .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                            blurRadius: 10,
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: selected
                                                    ? Icon(
                                                        Icons.check_rounded,
                                                        size: 16,
                                                        color: isDark
                                                            ? const Color(
                                                                0xFF041315,
                                                              )
                                                            : Colors.white,
                                                      )
                                                    : null,
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                label,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: selected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: selected
                                                      ? color
                                                      : palette.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        StaggeredEntrance(
                          index: 1,
                          child: _SettingsCard(
                            icon: Icons.translate_rounded,
                            title: AppText.t(
                              context,
                              'زبان و واحد پول',
                              'Language & Currency',
                            ),
                            children: [
                              _FieldLabel(
                                text: AppText.t(
                                  context,
                                  'زبان برنامه',
                                  'App Language',
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedSegmentedControl<AppLanguageMode>(
                                selected: _prefs.languageMode,
                                onChanged: _updateLanguageMode,
                                options: [
                                  SegmentOption(
                                    value: AppLanguageMode.system,
                                    label: AppText.t(context, 'سیستم', 'System'),
                                  ),
                                  const SegmentOption(
                                    value: AppLanguageMode.fa,
                                    label: 'فارسی',
                                  ),
                                  const SegmentOption(
                                    value: AppLanguageMode.en,
                                    label: 'English',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _FieldLabel(
                                text: AppText.t(
                                  context,
                                  'واحد پول پیش‌فرض',
                                  'Default Currency',
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedSegmentedControl<Currency>(
                                selected: _prefs.defaultCurrency,
                                onChanged: _updateDefaultCurrency,
                                options: [
                                  SegmentOption(
                                    value: Currency.toman,
                                    label: AppText.t(context, 'تومان', 'Toman'),
                                  ),
                                  SegmentOption(
                                    value: Currency.rial,
                                    label: AppText.t(context, 'ریال', 'Rial'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: palette.hairline),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppText.t(
                                              context,
                                              'نمایش اعداد فارسی (۱۲۳)',
                                              'Persian Numerals (۱۲۳)',
                                            ),
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: palette.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            AppText.t(
                                              context,
                                              'در حالت فارسی اعداد با ارقام فارسی نمایش داده می‌شوند',
                                              'Render digits in Persian format when Persian is active',
                                            ),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: palette.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch.adaptive(
                                      value: _prefs.usePersianDigits,
                                      activeTrackColor: palette.accent,
                                      onChanged: _updateUsePersianDigits,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        StaggeredEntrance(
                          index: 2,
                          child: _SettingsCard(
                            icon: Icons.cloud_done_rounded,
                            title: AppText.t(
                              context,
                              'پشتیبان‌گیری و بازیابی',
                              'Backup & Restore',
                            ),
                            children: [
                              _ActionTile(
                                icon: Icons.download_rounded,
                                iconColor: palette.credit,
                                title: AppText.t(
                                  context,
                                  'خروجی گرفتن (Backup)',
                                  'Export Backup',
                                ),
                                subtitle: AppText.t(
                                  context,
                                  'ذخیره فایل دیتابیس در حافظه دستگاه',
                                  'Save your encrypted-local database file',
                                ),
                                enabled: !_isBusy,
                                onTap: _exportData,
                              ),
                              const SizedBox(height: 10),
                              _ActionTile(
                                icon: Icons.upload_rounded,
                                iconColor: palette.event,
                                title: AppText.t(
                                  context,
                                  'بازیابی (Restore)',
                                  'Import Backup',
                                ),
                                subtitle: AppText.t(
                                  context,
                                  'بازگردانی اطلاعات از فایل پشتیبان (.db)',
                                  'Restore data instantly from a .db backup',
                                ),
                                enabled: !_isBusy,
                                onTap: _importData,
                              ),
                              if (_isBusy) ...[
                                const SizedBox(height: 14),
                                const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.6,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        StaggeredEntrance(
                          index: 3,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: palette.hairline),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: palette.hairline),
                                  ),
                                  child: Image.asset('assets/app_icon.png'),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppText.t(
                                          context,
                                          'حسابک • نسخه 2.0',
                                          'Hesabak • v2.0',
                                        ),
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppText.t(
                                          context,
                                          '۱۰۰٪ آفلاین • داده‌های شما فقط روی دستگاه شما ذخیره می‌شوند',
                                          '100% Offline • Your data stays privately on your device',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.textSecondary,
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
                ),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: palette.accent),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: HesabakPalette.of(context).textSecondary,
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HesabakPalette.of(context);
    return BouncyTap(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.5,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.hairline),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
