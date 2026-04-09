import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/ai_chat.dart';
import 'database_helper.dart';

class AiChatDao {
  const AiChatDao();

  Future<void> upsertSession(ChatSession session) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'chat_sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ChatSession>> getSessions({int limit = 50}) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'chat_sessions',
      orderBy: 'updatedAt DESC',
      limit: limit,
    );
    return data.map(ChatSession.fromMap).toList();
  }

  Future<void> addMessage(ChatMessage message) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'chat_messages',
      message.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ChatMessage>> getMessages(
    String sessionId, {
    int limit = 200,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final data = await db.query(
      'chat_messages',
      where: 'sessionId = ?',
      whereArgs: [sessionId],
      orderBy: 'createdAt ASC',
      limit: limit,
    );
    return data.map(ChatMessage.fromMap).toList();
  }

  Future<void> addToolAudit(ToolCallAuditRecord record) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'tool_call_audit',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
