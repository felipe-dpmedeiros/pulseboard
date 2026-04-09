import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _databaseVersion = 6;

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _openDatabase();
    return _database!;
  }

  Future<void> init() async {
    await database;
  }

  Future<Database> _openDatabase() async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final databasesPath = await getDatabasesPath();
    final path = p.join(databasesPath, 'pulseboard_pro.db');

    return openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE tasks (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            description TEXT,
            dueDate INTEGER,
            priority TEXT NOT NULL,
            category TEXT NOT NULL,
            isCompleted INTEGER NOT NULL,
            createdAt INTEGER NOT NULL,
            subtasks TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            type TEXT NOT NULL,
            category TEXT NOT NULL,
            date INTEGER NOT NULL,
            createdAt INTEGER NOT NULL,
            sourceType TEXT NOT NULL DEFAULT 'manual',
            sourceRef TEXT,
            confidenceScore REAL,
            rawDescription TEXT,
            isRecurring INTEGER NOT NULL DEFAULT 0,
            recurrenceInterval TEXT NOT NULL DEFAULT 'none',
            recurrenceGroupId TEXT,
            installmentIndex INTEGER,
            installmentTotal INTEGER,
            parentTransactionId TEXT,
            isInvestment INTEGER NOT NULL DEFAULT 0,
            investmentAssetId TEXT,
            externalHash TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE budgets (
            category TEXT PRIMARY KEY,
            limitValue REAL NOT NULL
          )
        ''');

        await _createV3Tables(db);
        await _createV4Tables(db);
        await _createV5Tables(db);
        await _createV6Tables(db);

        await _createIndexes(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE transactions ADD COLUMN sourceType TEXT NOT NULL DEFAULT 'manual'",
          );
          await db
              .execute('ALTER TABLE transactions ADD COLUMN sourceRef TEXT');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN confidenceScore REAL');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN rawDescription TEXT');
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN isRecurring INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            "ALTER TABLE transactions ADD COLUMN recurrenceInterval TEXT NOT NULL DEFAULT 'none'",
          );
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN recurrenceGroupId TEXT');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN installmentIndex INTEGER');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN installmentTotal INTEGER');
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN parentTransactionId TEXT');
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN isInvestment INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN investmentAssetId TEXT');
          await db
              .execute('ALTER TABLE transactions ADD COLUMN externalHash TEXT');
        }

        if (oldVersion < 3) {
          await _createV3Tables(db);
        }

        if (oldVersion < 4) {
          await _createV4Tables(db);
        }

        if (oldVersion < 5) {
          await _createV5Tables(db);
        }

        if (oldVersion < 6) {
          await _createV6Tables(db);
        }

        await _createIndexes(db);
      },
    );
  }

  static Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS statement_import_batches (
        id TEXT PRIMARY KEY,
        createdAt INTEGER NOT NULL,
        sourceFormat TEXT NOT NULL,
        rawInput TEXT NOT NULL,
        parsedCount INTEGER NOT NULL,
        confirmedCount INTEGER NOT NULL,
        status TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS statement_import_items (
        id TEXT PRIMARY KEY,
        batchId TEXT NOT NULL,
        lineRaw TEXT NOT NULL,
        title TEXT,
        amount REAL,
        type TEXT,
        category TEXT,
        date INTEGER,
        confidence REAL,
        approved INTEGER NOT NULL DEFAULT 0,
        createdTransactionId TEXT,
        errorMessage TEXT,
        FOREIGN KEY(batchId) REFERENCES statement_import_batches(id)
      )
    ''');
  }

  static Future<void> _createV4Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS investments (
        id TEXT PRIMARY KEY,
        ticker TEXT NOT NULL,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        quantity REAL NOT NULL,
        averagePrice REAL NOT NULL,
        currency TEXT NOT NULL,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS investment_quotes (
        ticker TEXT PRIMARY KEY,
        price REAL NOT NULL,
        currency TEXT NOT NULL,
        fetchedAt INTEGER NOT NULL,
        source TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _createV5Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_sessions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
        id TEXT PRIMARY KEY,
        sessionId TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        createdAt INTEGER NOT NULL,
        metadataJson TEXT,
        FOREIGN KEY(sessionId) REFERENCES chat_sessions(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS tool_call_audit (
        id TEXT PRIMARY KEY,
        sessionId TEXT,
        toolName TEXT NOT NULL,
        parametersJson TEXT NOT NULL,
        confirmed INTEGER NOT NULL DEFAULT 0,
        executed INTEGER NOT NULL DEFAULT 0,
        resultJson TEXT,
        createdAt INTEGER NOT NULL,
        FOREIGN KEY(sessionId) REFERENCES chat_sessions(id)
      )
    ''');
  }

  static Future<void> _createV6Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recurring_rules (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        intervalType TEXT NOT NULL,
        startDate INTEGER NOT NULL,
        endDate INTEGER,
        dayOfMonth INTEGER,
        active INTEGER NOT NULL DEFAULT 1,
        nextRunAt INTEGER NOT NULL,
        source TEXT NOT NULL DEFAULT 'manual',
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');
  }

  static Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions(date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_sourceType ON transactions(sourceType)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_externalHash ON transactions(externalHash)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_statement_items_batch ON statement_import_items(batchId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chat_messages_session ON chat_messages(sessionId, createdAt)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_recurring_rules_nextRunAt ON recurring_rules(nextRunAt)',
    );
  }
}
