
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  static final LocalDatabase instance = LocalDatabase._init();

  static Database? _database;

  LocalDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDB('expense_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT NOT NULL,
        firestoreId TEXT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        isIncome INTEGER NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending',
        updatedAt TEXT NOT NULL,
        isDeleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE category_budgets (
        userId TEXT NOT NULL,
        category TEXT NOT NULL,
        monthlyLimit REAL NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending',
        updatedAt TEXT NOT NULL,
        PRIMARY KEY (userId, category)
      )
    ''');

    await db.execute('''
      CREATE TABLE spending_limits (
        userId TEXT NOT NULL,
        period TEXT NOT NULL,
        amount REAL NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending',
        updatedAt TEXT NOT NULL,
        PRIMARY KEY (userId, period)
      )
    ''');

    await _createIndexes(db);
  }

  Future<void> _upgradeDB(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('''
        ALTER TABLE transactions
        ADD COLUMN updatedAt TEXT NOT NULL DEFAULT ''
      ''');

      await db.execute('''
        ALTER TABLE transactions
        ADD COLUMN isDeleted INTEGER NOT NULL DEFAULT 0
      ''');

      await db.execute('''
        ALTER TABLE category_budgets
        ADD COLUMN updatedAt TEXT NOT NULL DEFAULT ''
      ''');

      await db.execute('''
        ALTER TABLE spending_limits
        ADD COLUMN syncStatus TEXT NOT NULL DEFAULT 'pending'
      ''');

      await db.execute('''
        ALTER TABLE spending_limits
        ADD COLUMN updatedAt TEXT NOT NULL DEFAULT ''
      ''');
    }

    await _createIndexes(db);
  }

  Future<void> _createIndexes(DatabaseExecutor db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_user
      ON transactions(userId, isDeleted, date)
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_firestore
      ON transactions(userId, firestoreId)
      WHERE firestoreId IS NOT NULL
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_sync
      ON transactions(userId, syncStatus)
    ''');
  }
}
