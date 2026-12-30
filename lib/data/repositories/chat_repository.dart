import '../database/database_helper.dart';
import '../models/chat_message.dart';

/// Persists offline Smart Advisor chat messages in SQLite.
class ChatRepository {
  final DatabaseHelper _dbHelper;

  ChatRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<ChatMessage>> getAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'chat_messages',
      orderBy: 'id ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<ChatMessage> insert(ChatMessage msg) async {
    final db = await _dbHelper.database;
    final id = await db.insert('chat_messages', msg.toMap());
    return ChatMessage(
      id: id,
      sender: msg.sender,
      message: msg.message,
      createdAt: msg.createdAt,
    );
  }

  Future<void> clearAll() async {
    final db = await _dbHelper.database;
    await db.delete('chat_messages');
  }
}
