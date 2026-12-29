import 'package:flutter/foundation.dart';
import '../core/utils/date_utils_ext.dart';
import '../core/utils/smart_advisor_engine.dart';
import '../data/models/advisor_tip.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Evaluates SmartAdvisorEngine against local SQLite records.
class AdvisorProvider extends ChangeNotifier {
  final TransactionRepository _txnRepo;
  final BudgetRepository _budgetRepo;
  final CategoryRepository _catRepo;

  AdvisorProvider({
    TransactionRepository? txnRepo,
    BudgetRepository? budgetRepo,
    CategoryRepository? catRepo,
  })  : _txnRepo = txnRepo ?? TransactionRepository(),
        _budgetRepo = budgetRepo ?? BudgetRepository(),
        _catRepo = catRepo ?? CategoryRepository();

  List<AdvisorTip> _tips = [];
  bool _isLoading = false;

  List<AdvisorTip> get tips => _tips;
  AdvisorTip? get topTip => _tips.isEmpty ? null : _tips.first;
  bool get isLoading => _isLoading;

  Future<void> evaluateMonth(String monthKey) async {
    _isLoading = true;
    notifyListeners();

    try {
      final start = AppDateUtils.firstDayOfMonth(monthKey);
      final end = AppDateUtils.lastDayOfMonth(monthKey);
      final totals = await _txnRepo.getTotalsForRange(start, end);
      final budgets = await _budgetRepo.getForMonth(monthKey);
      final overallBudget = budgets.where((b) => b.isOverall).firstOrNull;
      final cats = await _catRepo.getAll(type: 'expense');
      final catNames = {for (final c in cats) c.id!: c.name};

      final currentByCatId =
          await _txnRepo.getCategoryExpensesForRange(start, end);
      final currentByName = <String, int>{
        for (final e in currentByCatId.entries)
          catNames[e.key] ?? 'Other': e.value,
      };

      // Same number of days in previous month
      final prevMonthKey = AppDateUtils.previousMonthKey(monthKey);
      final elapsed = AppDateUtils.daysElapsedInMonth(monthKey);
      final prevMaxDays = AppDateUtils.daysInMonth(prevMonthKey);
      final clampedDay = elapsed.clamp(1, prevMaxDays);
      final prevStart = AppDateUtils.firstDayOfMonth(prevMonthKey);
      final prevEnd =
          '$prevMonthKey-${clampedDay.toString().padLeft(2, '0')}';
      final prevByCatId =
          await _txnRepo.getCategoryExpensesForRange(prevStart, prevEnd);
      final prevByName = <String, int>{
        for (final e in prevByCatId.entries)
          catNames[e.key] ?? 'Other': e.value,
      };

      final expenseCount = await _txnRepo.countExpenses();

      _tips = SmartAdvisorEngine.evaluate(
        monthKey: monthKey,
        totalIncomePaise: totals.incomePaise,
        totalExpensePaise: totals.expensePaise,
        overallBudgetPaise: overallBudget?.limitPaise,
        categoryExpensesPaise: currentByName,
        lastMonthSameDaysExpensesPaise: prevByName,
        totalExpenseRecords: expenseCount,
      );
    } catch (_) {
      _tips = const [
        AdvisorTip(
          ruleId: 'INFO-ERR',
          title: 'Could not evaluate advice',
          message: 'Please refresh and try again.',
          figuresUsed: 'No data loaded',
          priority: 10,
          severity: 'info',
        ),
      ];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
