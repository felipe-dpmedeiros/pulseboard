import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/investment.dart';
import 'database_helper.dart';

class InvestmentDao {
  const InvestmentDao();

  Future<List<InvestmentAsset>> getAllAssets() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query('investments', orderBy: 'updatedAt DESC');
    return data.map(InvestmentAsset.fromMap).toList();
  }

  Future<void> upsertAsset(InvestmentAsset asset) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'investments',
      asset.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAsset(String id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('investments', where: 'id = ?', whereArgs: [id]);
  }

  Future<InvestmentQuote?> getQuote(String ticker) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'investment_quotes',
      where: 'ticker = ?',
      whereArgs: [ticker.toUpperCase()],
      limit: 1,
    );

    if (data.isEmpty) {
      return null;
    }
    return InvestmentQuote.fromMap(data.first);
  }

  Future<void> upsertQuote(InvestmentQuote quote) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'investment_quotes',
      quote.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, InvestmentQuote>> getQuotesByTickers(
    Iterable<String> tickers,
  ) async {
    final normalized = tickers
        .map((item) => item.trim().toUpperCase())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);

    if (normalized.isEmpty) {
      return const <String, InvestmentQuote>{};
    }

    final db = await DatabaseHelper.instance.database;
    final placeholders = List<String>.filled(normalized.length, '?').join(',');
    final data = await db.rawQuery(
      'SELECT * FROM investment_quotes WHERE ticker IN ($placeholders)',
      normalized,
    );

    final result = <String, InvestmentQuote>{};
    for (final row in data) {
      final quote = InvestmentQuote.fromMap(row);
      result[quote.ticker.toUpperCase()] = quote;
    }
    return result;
  }
}
