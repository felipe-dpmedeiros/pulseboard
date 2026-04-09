import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/statement_import.dart';
import 'database_helper.dart';

class StatementImportDao {
  const StatementImportDao();

  Future<void> upsertBatch(StatementImportBatch batch) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'statement_import_batches',
      batch.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> replaceItems({
    required String batchId,
    required List<StatementImportItem> items,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      await txn.delete(
        'statement_import_items',
        where: 'batchId = ?',
        whereArgs: [batchId],
      );

      final batch = txn.batch();
      for (final item in items) {
        batch.insert(
          'statement_import_items',
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<StatementImportBatch>> getRecentBatches({int limit = 30}) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'statement_import_batches',
      orderBy: 'createdAt DESC',
      limit: limit,
    );
    return data.map(StatementImportBatch.fromMap).toList();
  }

  Future<List<StatementImportItem>> getItemsByBatchId(String batchId) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'statement_import_items',
      where: 'batchId = ?',
      whereArgs: [batchId],
      orderBy: 'rowid ASC',
    );
    return data.map(StatementImportItem.fromMap).toList();
  }
}
