import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/category_model.dart';

/// Handles all SQLite operations for categories using parameterised queries.
class CategoryRepository {
  final DatabaseHelper _dbHelper;

  CategoryRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<CategoryModel>> getAll({String? type}) async {
    final db = await _dbHelper.database;
    final rows = type == null
        ? await db.query('categories', orderBy: 'is_default DESC, name ASC')
        : await db.query(
            'categories',
            where: 'type = ?',
            whereArgs: [type],
            orderBy: 'is_default DESC, name ASC',
          );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> insert(CategoryModel category) async {
    final db = await _dbHelper.database;
    return db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Returns true if the category is referenced by any transaction or budget.
  Future<bool> isInUse(int categoryId) async {
    final db = await _dbHelper.database;
    final txnCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM transactions WHERE category_id = ?',
            [categoryId],
          ),
        ) ??
        0;
    if (txnCount > 0) return true;

    final budgetCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM budgets WHERE category_id = ?',
            [categoryId],
          ),
        ) ??
        0;
    return budgetCount > 0;
  }

  Future<int> delete(int categoryId) async {
    final db = await _dbHelper.database;
    return db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [categoryId],
    );
  }
}
