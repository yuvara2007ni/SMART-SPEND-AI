import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';

/// Singleton SQLite helper managing schema creation, foreign keys, indexes,
/// and default seed data for Smart Spend AI.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, AppConstants.dbName);

    return openDatabase(
      fullPath,
      version: AppConstants.dbVersion,
      onConfigure: (db) async {
        // Required on every connection so foreign keys are enforced in SQLite.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 30),
        type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
        icon TEXT NOT NULL,
        color INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1))
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_categories_name_type
        ON categories (lower(trim(name)), type)
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
        amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
        category_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '' CHECK (length(note) <= 100),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_transactions_date ON transactions (date)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_category ON transactions (category_id)',
    );

    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month TEXT NOT NULL,
        category_id INTEGER,
        limit_paise INTEGER NOT NULL CHECK (limit_paise > 0),
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    // SQLite treats NULLs as distinct in UNIQUE constraints, so partial indexes
    // guarantee one overall budget per month and one per category per month.
    await db.execute('''
      CREATE UNIQUE INDEX idx_budgets_overall_month
        ON budgets (month)
        WHERE category_id IS NULL
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_budgets_category_month
        ON budgets (month, category_id)
        WHERE category_id IS NOT NULL
    ''');

    await db.execute('''
      CREATE TABLE alerts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month TEXT NOT NULL,
        category_id INTEGER,
        level INTEGER NOT NULL CHECK (level IN (80, 100)),
        message TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_alerts_overall_once
        ON alerts (month, level)
        WHERE category_id IS NULL
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_alerts_category_once
        ON alerts (month, category_id, level)
        WHERE category_id IS NOT NULL
    ''');

    await _createChatMessagesTable(db);
    await _seedDefaultCategories(db);
  }

  Future<void> _createChatMessagesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT NOT NULL CHECK (sender IN ('user', 'assistant')),
        message TEXT NOT NULL CHECK (length(trim(message)) > 0),
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createChatMessagesTable(db);
    }
  }

  Future<void> _seedDefaultCategories(Database db) async {
    final batch = db.batch();
    for (final cat in AppConstants.defaultExpenseCategories) {
      batch.insert('categories', {
        'name': cat['name'],
        'type': 'expense',
        'icon': cat['icon'],
        'color': cat['color'],
        'is_default': 1,
      });
    }
    for (final cat in AppConstants.defaultIncomeCategories) {
      batch.insert('categories', {
        'name': cat['name'],
        'type': 'income',
        'icon': cat['icon'],
        'color': cat['color'],
        'is_default': 1,
      });
    }
    await batch.commit(noResult: true);
  }

  /// Deletes all user records and restores default categories in one transaction.
  Future<void> resetAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('chat_messages');
      await txn.delete('alerts');
      await txn.delete('budgets');
      await txn.delete('transactions');
      await txn.delete('categories');
      final batch = txn.batch();
      for (final cat in AppConstants.defaultExpenseCategories) {
        batch.insert('categories', {
          'name': cat['name'],
          'type': 'expense',
          'icon': cat['icon'],
          'color': cat['color'],
          'is_default': 1,
        });
      }
      for (final cat in AppConstants.defaultIncomeCategories) {
        batch.insert('categories', {
          'name': cat['name'],
          'type': 'income',
          'icon': cat['icon'],
          'color': cat['color'],
          'is_default': 1,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
