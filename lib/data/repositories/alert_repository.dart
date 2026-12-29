import '../database/database_helper.dart';
import '../models/alert_model.dart';

/// Handles SQLite persistence for 80% / 100% budget alerts.
class AlertRepository {
  final DatabaseHelper _dbHelper;

  AlertRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<bool> exists({
    required String month,
    int? categoryId,
    required int level,
  }) async {
    final db = await _dbHelper.database;
    final rows = categoryId == null
        ? await db.query(
            'alerts',
            where: 'month = ? AND category_id IS NULL AND level = ?',
            whereArgs: [month, level],
            limit: 1,
          )
        : await db.query(
            'alerts',
            where: 'month = ? AND category_id = ? AND level = ?',
            whereArgs: [month, categoryId, level],
            limit: 1,
          );
    return rows.isNotEmpty;
  }

  Future<int> insert(AlertModel alert) async {
    final db = await _dbHelper.database;
    return db.insert('alerts', alert.toMap());
  }

  Future<List<AlertModel>> getForMonth(String month) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'alerts',
      where: 'month = ?',
      whereArgs: [month],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(AlertModel.fromMap).toList();
  }

  Future<int> markRead(int id) async {
    final db = await _dbHelper.database;
    return db.update(
      'alerts',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
