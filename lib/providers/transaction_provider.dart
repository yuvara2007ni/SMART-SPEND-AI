import 'package:flutter/foundation.dart';
import '../core/utils/date_utils_ext.dart';
import '../data/models/category_model.dart';
import '../data/models/transaction_model.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Manages categories, transactions, dashboard totals, and history filters.
class TransactionProvider extends ChangeNotifier {
  final TransactionRepository _txnRepo;
  final CategoryRepository _catRepo;

  TransactionProvider({
    TransactionRepository? txnRepo,
    CategoryRepository? catRepo,
  })  : _txnRepo = txnRepo ?? TransactionRepository(),
        _catRepo = catRepo ?? CategoryRepository();

  bool _isLoading = false;
  String? _error;

  List<CategoryModel> _categories = [];
  List<TransactionModel> _recentTransactions = [];
  List<TransactionModel> _filteredTransactions = [];
  int _balancePaise = 0;
  TotalsSummary _currentMonthTotals =
      const TotalsSummary(incomePaise: 0, expensePaise: 0);

  // Active history filters
  String _searchQuery = '';
  String? _filterType;
  int? _filterCategoryId;
  String? _filterStartDate;
  String? _filterEndDate;

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<CategoryModel> get categories => _categories;
  List<TransactionModel> get recentTransactions => _recentTransactions;
  List<TransactionModel> get filteredTransactions => _filteredTransactions;
  int get balancePaise => _balancePaise;
  TotalsSummary get currentMonthTotals => _currentMonthTotals;

  String get searchQuery => _searchQuery;
  String? get filterType => _filterType;
  int? get filterCategoryId => _filterCategoryId;
  String? get filterStartDate => _filterStartDate;
  String? get filterEndDate => _filterEndDate;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _filterType != null ||
      _filterCategoryId != null ||
      _filterStartDate != null ||
      _filterEndDate != null;

  List<CategoryModel> categoriesByType(String type) =>
      _categories.where((c) => c.type == type).toList();

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final monthKey = AppDateUtils.currentMonthKey();
      _categories = await _catRepo.getAll();
      _balancePaise = await _txnRepo.getOverallBalancePaise();
      _currentMonthTotals = await _txnRepo.getTotalsForMonth(monthKey);
      _recentTransactions = await _txnRepo.query(limit: 5);
      await _reloadFiltered();
    } catch (_) {
      _error = 'Could not load your records. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _reloadFiltered() async {
    _filteredTransactions = await _txnRepo.query(
      search: _searchQuery,
      type: _filterType,
      categoryId: _filterCategoryId,
      startDate: _filterStartDate,
      endDate: _filterEndDate,
    );
  }

  Future<void> applyFilters({
    String? search,
    String? type,
    int? categoryId,
    String? startDate,
    String? endDate,
    bool replaceType = false,
    bool replaceCategory = false,
    bool replaceDates = false,
  }) async {
    if (search != null) _searchQuery = search;
    if (replaceType) _filterType = type;
    if (replaceCategory) _filterCategoryId = categoryId;
    if (replaceDates) {
      _filterStartDate = startDate;
      _filterEndDate = endDate;
    }
    try {
      await _reloadFiltered();
      _error = null;
    } catch (_) {
      _error = 'Could not filter transactions.';
    }
    notifyListeners();
  }

  Future<void> clearFilters() async {
    _searchQuery = '';
    _filterType = null;
    _filterCategoryId = null;
    _filterStartDate = null;
    _filterEndDate = null;
    await _reloadFiltered();
    notifyListeners();
  }

  Future<bool> saveTransaction(TransactionModel txn) async {
    try {
      if (txn.id == null) {
        await _txnRepo.insert(txn);
      } else {
        await _txnRepo.update(txn);
      }
      await loadAll();
      return true;
    } catch (_) {
      _error = 'Could not save transaction. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTransaction(int id) async {
    try {
      await _txnRepo.delete(id);
      await loadAll();
      return true;
    } catch (_) {
      _error = 'Could not delete transaction. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<String?> addCategory(CategoryModel category) async {
    try {
      await _catRepo.insert(category);
      _categories = await _catRepo.getAll();
      notifyListeners();
      return null;
    } catch (_) {
      return 'A category with this name already exists.';
    }
  }

  Future<String?> deleteCategory(int categoryId) async {
    try {
      final inUse = await _catRepo.isInUse(categoryId);
      if (inUse) {
        return 'Cannot delete a category used by a transaction or budget.';
      }
      await _catRepo.delete(categoryId);
      _categories = await _catRepo.getAll();
      notifyListeners();
      return null;
    } catch (_) {
      return 'Could not delete category.';
    }
  }
}
