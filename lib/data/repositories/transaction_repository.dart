import 'package:sqflite/sqflite.dart';
import '../../core/utils/date_utils_ext.dart';
import '../database/database_helper.dart';
import '../models/transaction_model.dart';

/// Holds income and expense totals in integer paise.
class TotalsSummary {
  final int incomePaise;
  final int expensePaise;

  const TotalsSummary({required this.incomePaise, required this.expensePaise});

  int get netPaise => incomePaise - expensePaise;
}

/// Handles all SQLite operations for transactions using parameterised queries.
class TransactionRepository {
  final DatabaseHelper _dbHelper;

  TransactionRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<int> insert(TransactionModel txn) async {
    final db = await _dbHelper.database;
    return db.insert('transactions', txn.toMap());
  }

  Future<int> update(TransactionModel txn) async {
    final db = await _dbHelper.database;
    return db.update(
      'transactions',
      txn.toMap(),
      where: 'id = ?',
      whereArgs: [txn.id],
    );
  }

  Future<int> delete(int id) async {
    final db = await _dbHelper.database;
    return db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Queries transactions joined with category info, newest first.
  Future<List<TransactionModel>> query({
    String? search,
    String? type,
    int? categoryId,
    String? startDate,
    String? endDate,
    int? limit,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>[];
    final args = <Object>[];

    if (type != null && type.isNotEmpty) {
      whereParts.add('t.type = ?');
      args.add(type);
    }
    if (categoryId != null) {
      whereParts.add('t.category_id = ?');
      args.add(categoryId);
    }
    if (startDate != null && startDate.isNotEmpty) {
      whereParts.add('t.date >= ?');
      args.add(startDate);
    }
    if (endDate != null && endDate.isNotEmpty) {
      whereParts.add('t.date <= ?');
      args.add(endDate);
    }
    if (search != null && search.trim().isNotEmpty) {
      final like = '%${search.trim().toLowerCase()}%';
      whereParts.add('(lower(t.note) LIKE ? OR lower(c.name) LIKE ?)');
      args.addAll([like, like]);
    }

    final whereSql = whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';
    final limitSql = limit != null ? 'LIMIT ?' : '';
    if (limit != null) args.add(limit);

    final sql = '''
      SELECT t.*, c.name AS category_name, c.icon AS category_icon, c.color AS category_color
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      $whereSql
      ORDER BY t.date DESC, t.created_at DESC, t.id DESC
      $limitSql
    ''';

    final rows = await db.rawQuery(sql, args);
    return rows.map(TransactionModel.fromMap).toList();
  }

  /// Returns overall balance across all records: all income - all expenses (BR-01).
  Future<int> getOverallBalancePaise() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_total,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_total
      FROM transactions
    ''');
    final row = rows.first;
    final income = (row['income_total'] as int?) ?? 0;
    final expense = (row['expense_total'] as int?) ?? 0;
    return income - expense;
  }

  Future<TotalsSummary> getTotalsForRange(String startDate, String endDate) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_total,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_total
      FROM transactions
      WHERE date >= ? AND date <= ?
      ''',
      [startDate, endDate],
    );
    final row = rows.first;
    return TotalsSummary(
      incomePaise: (row['income_total'] as int?) ?? 0,
      expensePaise: (row['expense_total'] as int?) ?? 0,
    );
  }

  Future<TotalsSummary> getTotalsForMonth(String monthKey) => getTotalsForRange(
        AppDateUtils.firstDayOfMonth(monthKey),
        AppDateUtils.lastDayOfMonth(monthKey),
      );

  /// Returns expense totals grouped by category_id for [startDate]..[endDate].
  Future<Map<int, int>> getCategoryExpensesForRange(
    String startDate,
    String endDate,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT category_id, SUM(amount_paise) AS total_paise
      FROM transactions
      WHERE type = 'expense' AND date >= ? AND date <= ?
      GROUP BY category_id
      ''',
      [startDate, endDate],
    );
    return {
      for (final r in rows)
        r['category_id'] as int: (r['total_paise'] as int?) ?? 0,
    };
  }

  /// Returns daily expense totals for [startDate]..[endDate].
  Future<Map<String, int>> getDailyExpensesForRange(
    String startDate,
    String endDate,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT date, SUM(amount_paise) AS total_paise
      FROM transactions
      WHERE type = 'expense' AND date >= ? AND date <= ?
      GROUP BY date
      ORDER BY date ASC
      ''',
      [startDate, endDate],
    );
    return {
      for (final r in rows) r['date'] as String: (r['total_paise'] as int?) ?? 0,
    };
  }

  Future<int> countExpenses() async {
    final db = await _dbHelper.database;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM transactions WHERE type = 'expense'",
          ),
        ) ??
        0;
  }
}
