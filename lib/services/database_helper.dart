import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/app_preferences.dart';
import '../models/contact.dart';
import '../models/transaction.dart';

class DatabaseHelper {
  static DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  static const int _dbVersion = 4;
  static const List<int> _sqliteMagic = [
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66,
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00,
  ];

  DatabaseHelper._init();
  DatabaseHelper.internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('hesabak.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<String> getDatabaseFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'hesabak.db');
  }

  Future<String> getSuggestedBackupPath() async {
    final dbPath = await getDatabaseFilePath();
    final dir = dirname(dbPath);
    final base = basenameWithoutExtension(dbPath);
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    return join(dir, '${base}_backup_$stamp.db');
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<Uint8List> exportDatabaseBytes() async {
    // Ensure database exists and all pending writes are flushed before copying.
    final db = await database;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // Ignore if database is not using WAL mode.
    }
    final sourcePath = await getDatabaseFilePath();
    await closeDatabase();
    final file = File(sourcePath);
    if (!await file.exists()) {
      throw const FileSystemException('Database file does not exist');
    }
    return await file.readAsBytes();
  }

  Future<void> exportDatabase(String targetPath) async {
    final bytes = await exportDatabaseBytes();
    final targetFile = File(targetPath);
    await targetFile.parent.create(recursive: true);
    await targetFile.writeAsBytes(bytes, flush: true);
  }

  static bool isValidSqliteBytes(Uint8List bytes) {
    if (bytes.length < 100) return false;
    for (int i = 0; i < _sqliteMagic.length; i++) {
      if (bytes[i] != _sqliteMagic[i]) return false;
    }
    return true;
  }

  Future<void> importDatabaseBytes(Uint8List bytes) async {
    if (!isValidSqliteBytes(bytes)) {
      throw const FormatException('Invalid SQLite backup file');
    }

    final destinationPath = await getDatabaseFilePath();
    await closeDatabase();

    // Clean up any stale WAL/SHM journal files so SQLite reads the restored file cleanly.
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final journal = File('$destinationPath$suffix');
      if (await journal.exists()) {
        await journal.delete();
      }
    }

    final destFile = File(destinationPath);
    await destFile.parent.create(recursive: true);
    await destFile.writeAsBytes(bytes, flush: true);

    // Reopen immediately to trigger schema migrations and verify readability.
    await database;
  }

  Future<void> importDatabase(String sourcePath) async {
    final bytes = await File(sourcePath).readAsBytes();
    await importDatabaseBytes(bytes);
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        isPinned INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        colorIndex INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        contactId TEXT NOT NULL,
        amount REAL,
        currency TEXT,
        type TEXT NOT NULL,
        description TEXT,
        dateTime TEXT NOT NULL,
        FOREIGN KEY (contactId) REFERENCES contacts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_contactId ON transactions(contactId)',
    );

    await _createSettingsTable(db);
    await _ensureDefaultCurrencyRow(db);
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createSettingsTable(db);
      await _ensureDefaultCurrencyRow(db);
    }
    if (oldVersion < 3) {
      await _migrateTransactionsToRial(db);
    }
    if (oldVersion < 4) {
      final columns = await db.rawQuery('PRAGMA table_info(contacts)');
      final colNames = columns.map((row) => row['name'] as String).toSet();
      if (!colNames.contains('isPinned')) {
        await db.execute(
          'ALTER TABLE contacts ADD COLUMN isPinned INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!colNames.contains('note')) {
        await db.execute('ALTER TABLE contacts ADD COLUMN note TEXT');
      }
      if (!colNames.contains('colorIndex')) {
        await db.execute(
          'ALTER TABLE contacts ADD COLUMN colorIndex INTEGER NOT NULL DEFAULT 0',
        );
      }
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_contactId ON transactions(contactId)',
      );
    }
  }

  Future<void> _migrateTransactionsToRial(Database db) async {
    // Normalize all stored amounts to rial.
    await db.execute('''
      UPDATE transactions
      SET amount = amount * 10, currency = 'rial'
      WHERE currency = 'toman'
    ''');
    await db.execute('''
      UPDATE transactions
      SET currency = 'rial'
      WHERE currency IS NULL OR currency != 'rial'
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _ensureDefaultCurrencyRow(Database db) async {
    await db.insert(
      'settings',
      {'key': 'default_currency', 'value': Currency.toman.name},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // Contact operations
  Future<List<Contact>> getAllContacts() async {
    final db = await instance.database;
    final contactsData = await db.query('contacts');
    final allTransactionsData = await db.query(
      'transactions',
      orderBy: 'dateTime ASC',
    );

    final Map<String, List<FinancialTransaction>> txByContact = {};
    for (final row in allTransactionsData) {
      final contactId = row['contactId'] as String;
      txByContact
          .putIfAbsent(contactId, () => [])
          .add(FinancialTransaction.fromMap(row));
    }

    return contactsData.map((contactMap) {
      final id = contactMap['id'] as String;
      return Contact.fromMap(contactMap, txByContact[id] ?? []);
    }).toList();
  }

  Future<int> insertContact(Contact contact) async {
    final db = await instance.database;
    return await db.insert(
      'contacts',
      contact.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateContact(Contact contact) async {
    final db = await instance.database;
    return await db.update(
      'contacts',
      contact.toMap(),
      where: 'id = ?',
      whereArgs: [contact.id],
    );
  }

  Future<int> setContactPinned(String id, bool isPinned) async {
    final db = await instance.database;
    return await db.update(
      'contacts',
      {'isPinned': isPinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteContact(String id) async {
    final db = await instance.database;
    return await db.delete('contacts', where: 'id = ?', whereArgs: [id]);
  }

  // Transaction operations
  Future<int> insertTransaction(
    FinancialTransaction transaction,
    String contactId,
  ) async {
    final db = await instance.database;
    return await db.insert(
      'transactions',
      transaction.toMap(contactId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> deleteTransaction(String id) async {
    final db = await instance.database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateTransaction(
    FinancialTransaction transaction,
    String contactId,
  ) async {
    final db = await instance.database;
    return await db.update(
      'transactions',
      transaction.toMap(contactId),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  // Settings helpers
  Future<String?> _getSetting(String key) async {
    final db = await instance.database;
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> _setSetting(String key, String value) async {
    final db = await instance.database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<AppPreferences> getPreferences() async {
    final currency = await getDefaultCurrency();
    final themeMode = await getThemeMode();
    final languageMode = await getLanguageMode();
    final accentColor = await getAccentColor();
    final usePersianDigits = await getUsePersianDigits();
    return AppPreferences(
      themeMode: themeMode,
      languageMode: languageMode,
      defaultCurrency: currency,
      accentColor: accentColor,
      usePersianDigits: usePersianDigits,
    );
  }

  Future<Currency> getDefaultCurrency() async {
    final value = await _getSetting('default_currency');
    if (value == null) {
      await setDefaultCurrency(Currency.toman);
      return Currency.toman;
    }
    return Currency.values.firstWhere(
      (e) => e.name == value,
      orElse: () => Currency.toman,
    );
  }

  Future<void> setDefaultCurrency(Currency currency) async {
    await _setSetting('default_currency', currency.name);
  }

  Future<ThemeMode> getThemeMode() async {
    final value = await _getSetting('theme_mode');
    if (value == null) {
      await setThemeMode(ThemeMode.system);
      return ThemeMode.system;
    }
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _setSetting('theme_mode', value);
  }

  Future<AppLanguageMode> getLanguageMode() async {
    final value = await _getSetting('language_mode');
    if (value == null) {
      await setLanguageMode(AppLanguageMode.system);
      return AppLanguageMode.system;
    }
    return switch (value) {
      'en' => AppLanguageMode.en,
      'fa' => AppLanguageMode.fa,
      _ => AppLanguageMode.system,
    };
  }

  Future<void> setLanguageMode(AppLanguageMode mode) async {
    final value = switch (mode) {
      AppLanguageMode.system => 'system',
      AppLanguageMode.en => 'en',
      AppLanguageMode.fa => 'fa',
    };
    await _setSetting('language_mode', value);
  }

  Future<AppAccentColor> getAccentColor() async {
    final value = await _getSetting('accent_color');
    if (value == null) return AppAccentColor.emerald;
    return AppAccentColor.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AppAccentColor.emerald,
    );
  }

  Future<void> setAccentColor(AppAccentColor color) async {
    await _setSetting('accent_color', color.name);
  }

  Future<bool> getUsePersianDigits() async {
    final value = await _getSetting('use_persian_digits');
    return value == 'true';
  }

  Future<void> setUsePersianDigits(bool value) async {
    await _setSetting('use_persian_digits', value ? 'true' : 'false');
  }
}
