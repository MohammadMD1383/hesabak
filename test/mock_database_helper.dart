import 'package:material_ui/material_ui.dart';
import 'package:hesabak/models/app_preferences.dart';
import 'package:hesabak/models/contact.dart';
import 'package:hesabak/models/transaction.dart';
import 'package:hesabak/services/database_helper.dart';

class InMemoryDatabaseHelper extends DatabaseHelper {
  InMemoryDatabaseHelper() : super.internal();

  final List<Contact> contacts = [];
  AppPreferences preferences = const AppPreferences(
    languageMode: AppLanguageMode.fa,
  );

  @override
  Future<List<Contact>> getAllContacts() async => List<Contact>.from(contacts);

  @override
  Future<int> insertContact(Contact contact) async {
    contacts.removeWhere((c) => c.id == contact.id);
    contacts.add(contact);
    return 1;
  }

  @override
  Future<int> updateContact(Contact contact) async {
    final idx = contacts.indexWhere((c) => c.id == contact.id);
    if (idx != -1) {
      contacts[idx] = contact;
    }
    return 1;
  }

  @override
  Future<int> setContactPinned(String id, bool isPinned) async {
    final idx = contacts.indexWhere((c) => c.id == id);
    if (idx != -1) {
      contacts[idx] = contacts[idx].copyWith(isPinned: isPinned);
    }
    return 1;
  }

  @override
  Future<int> deleteContact(String id) async {
    contacts.removeWhere((c) => c.id == id);
    return 1;
  }

  @override
  Future<int> insertTransaction(
    FinancialTransaction transaction,
    String contactId,
  ) async {
    return 1;
  }

  @override
  Future<int> updateTransaction(
    FinancialTransaction transaction,
    String contactId,
  ) async {
    return 1;
  }

  @override
  Future<int> deleteTransaction(String id) async => 1;

  @override
  Future<AppPreferences> getPreferences() async => preferences;

  @override
  Future<Currency> getDefaultCurrency() async => preferences.defaultCurrency;

  @override
  Future<void> setDefaultCurrency(Currency currency) async {
    preferences = preferences.copyWith(defaultCurrency: currency);
  }

  @override
  Future<ThemeMode> getThemeMode() async => preferences.themeMode;

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    preferences = preferences.copyWith(themeMode: mode);
  }

  @override
  Future<AppLanguageMode> getLanguageMode() async => preferences.languageMode;

  @override
  Future<void> setLanguageMode(AppLanguageMode mode) async {
    preferences = preferences.copyWith(languageMode: mode);
  }

  @override
  Future<AppAccentColor> getAccentColor() async => preferences.accentColor;

  @override
  Future<void> setAccentColor(AppAccentColor color) async {
    preferences = preferences.copyWith(accentColor: color);
  }

  @override
  Future<bool> getUsePersianDigits() async => preferences.usePersianDigits;

  @override
  Future<void> setUsePersianDigits(bool value) async {
    preferences = preferences.copyWith(usePersianDigits: value);
  }
}
