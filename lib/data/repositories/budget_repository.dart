import '../database/database_helper.dart';
import '../models/budget_model.dart';

/// Handles all SQLite operations for monthly overall and category budgets.
class BudgetRepository {
  final DatabaseHelper _dbHelper;

  BudgetRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<BudgetModel>> getForMonth(String monthKey) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT b.*, c.name AS category_name
      FROM budgets b
      LEFT JOIN categories c ON c.id = b.category_id
      WHERE b.month = ?
      ORDER BY CASE WHEN b.category_id IS NULL THEN 0 ELSE 1 END, c.name ASC
      ''',
      [monthKey],
    );
    return rows.map(BudgetModel.fromMap).toList();
  }

  /// Inserts or updates a budget, respecting the single overall budget per month.
  Future<void> upsert(BudgetModel budget) async {
    final db = await _dbHelper.database;
    final existing = budget.categoryId == null
        ? await db.query(
            'budgets',
            where: 'month = ? AND category_id IS NULL',
            whereArgs: [budget.month],
            limit: 1,
          )
        : await db.query(
            'budgets',
            where: 'month = ? AND category_id = ?',
            whereArgs: [budget.month, budget.categoryId],
            limit: 1,
          );

    if (existing.isEmpty) {
      await db.insert('budgets', budget.toMap());
    } else {
      await db.update(
        'budgets',
        {'limit_paise': budget.limitPaise},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    }
  }

  Future<int> delete(int id) async {
    final db = await _dbHelper.database;
    return db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }
}
