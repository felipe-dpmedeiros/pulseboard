import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/recurring_rule.dart';
import '../models/budget.dart';
import '../models/transaction.dart' as finance;
import 'database_helper.dart';

class TransactionDao {
  const TransactionDao();

  Future<List<finance.Transaction>> getAllTransactions() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'transactions',
      orderBy: 'date DESC',
    );
    return data.map(finance.Transaction.fromMap).toList();
  }

  Future<void> insertTransaction(finance.Transaction item) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'transactions',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertTransactions(List<finance.Transaction> items) async {
    if (items.isEmpty) {
      return;
    }

    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          'transactions',
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertRecurringRule(RecurringRule rule) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'recurring_rules',
      rule.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertRecurringRules(List<RecurringRule> rules) async {
    if (rules.isEmpty) {
      return;
    }

    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final rule in rules) {
        batch.insert(
          'recurring_rules',
          rule.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<RecurringRule>> getDueRecurringRules(DateTime now) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'recurring_rules',
      where: 'active = 1 AND nextRunAt <= ?',
      whereArgs: [now.millisecondsSinceEpoch],
      orderBy: 'nextRunAt ASC',
    );
    return data.map(RecurringRule.fromMap).toList(growable: false);
  }

  Future<List<RecurringRule>> getAllRecurringRules() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'recurring_rules',
      orderBy: 'nextRunAt ASC',
    );
    return data.map(RecurringRule.fromMap).toList(growable: false);
  }

  Future<finance.Transaction?> findByExternalHash(String externalHash) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'transactions',
      where: 'externalHash = ?',
      whereArgs: [externalHash],
      limit: 1,
    );

    if (data.isEmpty) {
      return null;
    }

    return finance.Transaction.fromMap(data.first);
  }

  Future<Map<String, String>> findExistingTransactionIdsByExternalHashes(
    Iterable<String> externalHashes,
  ) async {
    final normalized = externalHashes
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);

    if (normalized.isEmpty) {
      return const <String, String>{};
    }

    final db = await DatabaseHelper.instance.database;
    final placeholders = List<String>.filled(normalized.length, '?').join(',');
    final data = await db.query(
      'transactions',
      columns: ['id', 'externalHash'],
      where: 'externalHash IN ($placeholders)',
      whereArgs: normalized,
    );

    final result = <String, String>{};
    for (final row in data) {
      final id = row['id'] as String?;
      final hash = row['externalHash'] as String?;
      if (id == null || hash == null || hash.isEmpty) {
        continue;
      }
      result[hash] = id;
    }

    return result;
  }

  Future<List<finance.Transaction>> getRecurringBaseTransactions() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'transactions',
      where: 'isRecurring = 1',
      orderBy: 'date DESC',
    );
    return data.map(finance.Transaction.fromMap).toList();
  }

  Future<void> deleteTransaction(String id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearTransactions() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('transactions');
  }

  Future<List<Budget>> getBudgets() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query('budgets');
    return data.map(Budget.fromMap).toList();
  }

  Future<void> upsertBudget(Budget budget) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearBudgets() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('budgets');
  }
}
