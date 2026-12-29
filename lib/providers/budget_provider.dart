import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/date_utils_ext.dart';
import '../core/utils/money_utils.dart';
import '../data/models/alert_model.dart';
import '../data/models/budget_model.dart';
import '../data/repositories/alert_repository.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Manages monthly overall & category budgets and 80%/100% alert generation.
class BudgetProvider extends ChangeNotifier {
  final BudgetRepository _budgetRepo;
  final TransactionRepository _txnRepo;
  final AlertRepository _alertRepo;

  BudgetProvider({
    BudgetRepository? budgetRepo,
    TransactionRepository? txnRepo,
    AlertRepository? alertRepo,
  })  : _budgetRepo = budgetRepo ?? BudgetRepository(),
        _txnRepo = txnRepo ?? TransactionRepository(),
        _alertRepo = alertRepo ?? AlertRepository();

  String _selectedMonth = AppDateUtils.currentMonthKey();
  List<BudgetModel> _budgets = [];
  Map<int, int> _spentByCategory = {};
  int _overallSpentPaise = 0;
  List<AlertModel> _alerts = [];
  bool _isLoading = false;
  String? _error;

  String get selectedMonth => _selectedMonth;
  List<BudgetModel> get budgets => _budgets;
  Map<int, int> get spentByCategory => _spentByCategory;
  int get overallSpentPaise => _overallSpentPaise;
  List<AlertModel> get alerts => _alerts;
  bool get isLoading => _isLoading;
  String? get error => _error;

  BudgetModel? get overallBudget {
    for (final b in _budgets) {
      if (b.isOverall) return b;
    }
    return null;
  }

  List<BudgetModel> get categoryBudgets =>
      _budgets.where((b) => !b.isOverall).toList();

  int spentForBudget(BudgetModel b) =>
      b.isOverall ? _overallSpentPaise : (_spentByCategory[b.categoryId] ?? 0);

  double percentUsed(BudgetModel b) {
    if (b.limitPaise <= 0) return 0;
    return (spentForBudget(b) / b.limitPaise) * 100.0;
  }

  Future<void> loadMonth(String monthKey) async {
    _selectedMonth = monthKey;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final start = AppDateUtils.firstDayOfMonth(monthKey);
      final end = AppDateUtils.lastDayOfMonth(monthKey);
      _budgets = await _budgetRepo.getForMonth(monthKey);
      final totals = await _txnRepo.getTotalsForRange(start, end);
      _overallSpentPaise = totals.expensePaise;
      _spentByCategory = await _txnRepo.getCategoryExpensesForRange(start, end);
      _alerts = await _alertRepo.getForMonth(monthKey);
    } catch (_) {
      _error = 'Could not load budgets.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveBudget({
    required String monthKey,
    int? categoryId,
    required int limitPaise,
  }) async {
    try {
      await _budgetRepo.upsert(
        BudgetModel(
          month: monthKey,
          categoryId: categoryId,
          limitPaise: limitPaise,
        ),
      );
      await loadMonth(monthKey);
      return true;
    } catch (_) {
      _error = 'Could not save budget.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBudget(int id) async {
    try {
      await _budgetRepo.delete(id);
      await loadMonth(_selectedMonth);
      return true;
    } catch (_) {
      _error = 'Could not remove budget.';
      notifyListeners();
      return false;
    }
  }

  /// Checks all budgets for [monthKey] and logs any new 80% / 100% alerts once.
  /// Returns newly created alerts so the caller can dispatch local notifications.
  Future<List<AlertModel>> checkAndRecordNewAlerts(String monthKey) async {
    final created = <AlertModel>[];
    final start = AppDateUtils.firstDayOfMonth(monthKey);
    final end = AppDateUtils.lastDayOfMonth(monthKey);
    final budgets = await _budgetRepo.getForMonth(monthKey);
    if (budgets.isEmpty) return created;

    final totals = await _txnRepo.getTotalsForRange(start, end);
    final byCat = await _txnRepo.getCategoryExpensesForRange(start, end);

    for (final b in budgets) {
      final spent = b.isOverall ? totals.expensePaise : (byCat[b.categoryId] ?? 0);
      if (b.limitPaise <= 0) continue;
      final pct = (spent / b.limitPaise) * 100.0;
      final label = b.isOverall ? 'Monthly budget' : '${b.categoryName ?? "Category"} budget';

      for (final level in [
        AppConstants.alertWarningPercent,
        AppConstants.alertLimitPercent,
      ]) {
        if (pct < level) continue;
        final alreadySent = await _alertRepo.exists(
          month: monthKey,
          categoryId: b.categoryId,
          level: level,
        );
        if (alreadySent) continue;

        final message = level == 100
            ? '$label reached 100%: spent ${MoneyUtils.formatPaise(spent)} of ${MoneyUtils.formatPaise(b.limitPaise)}.'
            : '$label reached ${pct.toStringAsFixed(0)}%: spent ${MoneyUtils.formatPaise(spent)} of ${MoneyUtils.formatPaise(b.limitPaise)}.';

        final alert = AlertModel(
          month: monthKey,
          categoryId: b.categoryId,
          level: level,
          message: message,
          createdAt: DateTime.now().toIso8601String(),
        );
        await _alertRepo.insert(alert);
        created.add(alert);
      }
    }

    if (created.isNotEmpty && monthKey == _selectedMonth) {
      _alerts = await _alertRepo.getForMonth(monthKey);
      notifyListeners();
    }
    return created;
  }

  Future<void> markAlertRead(int id) async {
    await _alertRepo.markRead(id);
    _alerts = await _alertRepo.getForMonth(_selectedMonth);
    notifyListeners();
  }
}
