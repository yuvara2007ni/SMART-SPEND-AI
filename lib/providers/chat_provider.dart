import 'package:flutter/foundation.dart';
import '../core/utils/advisor_chat_engine.dart';
import '../core/utils/date_utils_ext.dart';
import '../data/models/chat_message.dart';
import '../data/repositories/budget_repository.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/transaction_repository.dart';

/// Manages local SQLite chat history and offline Smart Advisor Q&A responses.
class ChatProvider extends ChangeNotifier {
  final ChatRepository _chatRepo;
  final TransactionRepository _txnRepo;
  final BudgetRepository _budgetRepo;
  final CategoryRepository _catRepo;

  ChatProvider({
    ChatRepository? chatRepo,
    TransactionRepository? txnRepo,
    BudgetRepository? budgetRepo,
    CategoryRepository? catRepo,
  })  : _chatRepo = chatRepo ?? ChatRepository(),
        _txnRepo = txnRepo ?? TransactionRepository(),
        _budgetRepo = budgetRepo ?? BudgetRepository(),
        _catRepo = catRepo ?? CategoryRepository();

  List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isSending = false;
  String? _errorMessage;

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadMessages() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _messages = await _chatRepo.getAll();
    } catch (e) {
      _errorMessage = 'Could not load chat history. Please try again.';
      debugPrint('ChatProvider loadMessages error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final now = DateTime.now();
      final userMsg = await _chatRepo.insert(
        ChatMessage(
          sender: 'user',
          message: text,
          createdAt: now.toIso8601String(),
        ),
      );
      _messages = [..._messages, userMsg];
      notifyListeners();

      // Brief pause so the typing indicator feels natural and responsive.
      await Future<void>.delayed(const Duration(milliseconds: 220));

      final snapshot = await _buildSnapshot(now);
      final replyText = AdvisorChatEngine.reply(text, snapshot, now: now);

      final botMsg = await _chatRepo.insert(
        ChatMessage(
          sender: 'assistant',
          message: replyText,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      _messages = [..._messages, botMsg];
    } catch (e) {
      _errorMessage =
          'Could not generate a reply right now. Please try again.';
      debugPrint('ChatProvider sendMessage error: $e');
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> clearChat() async {
    _errorMessage = null;
    try {
      await _chatRepo.clearAll();
      _messages = [];
    } catch (e) {
      _errorMessage = 'Could not clear chat history.';
      debugPrint('ChatProvider clearChat error: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<ChatFinancialSnapshot> _buildSnapshot(DateTime now) async {
    final monthKey = AppDateUtils.toMonthKey(now);
    final monthStart = AppDateUtils.firstDayOfMonth(monthKey);
    final monthEnd = AppDateUtils.lastDayOfMonth(monthKey);
    final todayStr = AppDateUtils.toIsoDate(now);
    final weekStartStr =
        AppDateUtils.toIsoDate(now.subtract(const Duration(days: 6)));

    final balance = await _txnRepo.getOverallBalancePaise();
    final monthTotals = await _txnRepo.getTotalsForRange(monthStart, monthEnd);
    final todayTotals = await _txnRepo.getTotalsForRange(todayStr, todayStr);
    final weekTotals = await _txnRepo.getTotalsForRange(weekStartStr, todayStr);
    final budgets = await _budgetRepo.getForMonth(monthKey);
    final cats = await _catRepo.getAll(type: 'expense');
    final catNames = {for (final c in cats) c.id!: c.name};

    final overallBudget = budgets.where((b) => b.isOverall).firstOrNull;
    final categoryBudgets = <String, int>{
      for (final b in budgets.where((b) => !b.isOverall))
        catNames[b.categoryId] ?? 'Other': b.limitPaise,
    };

    final curById =
        await _txnRepo.getCategoryExpensesForRange(monthStart, monthEnd);
    final curByName = <String, int>{
      for (final e in curById.entries) catNames[e.key] ?? 'Other': e.value,
    };

    final prevMonthKey = AppDateUtils.previousMonthKey(monthKey);
    final elapsed = AppDateUtils.daysElapsedInMonth(monthKey, now: now);
    final prevMaxDays = AppDateUtils.daysInMonth(prevMonthKey);
    final clampedDay = elapsed.clamp(1, prevMaxDays);
    final prevStart = AppDateUtils.firstDayOfMonth(prevMonthKey);
    final prevEnd = '$prevMonthKey-${clampedDay.toString().padLeft(2, '0')}';
    final prevById =
        await _txnRepo.getCategoryExpensesForRange(prevStart, prevEnd);
    final prevByName = <String, int>{
      for (final e in prevById.entries) catNames[e.key] ?? 'Other': e.value,
    };

    final expenseCount = await _txnRepo.countExpenses();
    final recent = await _txnRepo.query(limit: 5);

    return ChatFinancialSnapshot(
      monthKey: monthKey,
      overallBalancePaise: balance,
      monthlyIncomePaise: monthTotals.incomePaise,
      monthlyExpensePaise: monthTotals.expensePaise,
      todayExpensePaise: todayTotals.expensePaise,
      weekExpensePaise: weekTotals.expensePaise,
      overallBudgetPaise: overallBudget?.limitPaise,
      categoryBudgetsPaise: categoryBudgets,
      categoryExpensesPaise: curByName,
      lastMonthSameDaysExpensesPaise: prevByName,
      totalExpenseRecords: expenseCount,
      recentTransactions: recent,
    );
  }
}
