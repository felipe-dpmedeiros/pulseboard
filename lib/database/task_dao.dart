import '../models/task.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'database_helper.dart';

class TaskDao {
  const TaskDao();

  Future<List<Task>> getAll() async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'tasks',
      orderBy: 'createdAt DESC',
    );
    return data.map(Task.fromMap).toList();
  }

  Future<void> insert(Task task) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'tasks',
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> update(Task task) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<void> delete(String id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearAll() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('tasks');
  }
}
