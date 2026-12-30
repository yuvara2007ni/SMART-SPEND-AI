import '../../data/models/transaction_model.dart';
import 'date_utils_ext.dart';
import 'money_utils.dart';

/// Snapshot of real SQLite financial figures passed into [AdvisorChatEngine].
class ChatFinancialSnapshot {
  final String monthKey;
  final int overallBalancePaise;
  final int monthlyIncomePaise;
  final int monthlyExpensePaise;
  final int todayExpensePaise;
  final int weekExpensePaise;
  final int? overallBudgetPaise;
  final Map<String, int> categoryBudgetsPaise;
  final Map<String, int> categoryExpensesPaise;
  final Map<String, int> lastMonthSameDaysExpensesPaise;
  final int totalExpenseRecords;
  final List<TransactionModel> recentTransactions;

  const ChatFinancialSnapshot({
    required this.monthKey,
    required this.overallBalancePaise,
    required this.monthlyIncomePaise,
    required this.monthlyExpensePaise,
    required this.todayExpensePaise,
    required this.weekExpensePaise,
    required this.overallBudgetPaise,
    required this.categoryBudgetsPaise,
    required this.categoryExpensesPaise,
    required this.lastMonthSameDaysExpensesPaise,
    required this.totalExpenseRecords,
    required this.recentTransactions,
  });
}

/// Pure-Dart offline chatbot engine that answers student questions about
/// expenses, income, budgets, and savings using real SQLite data.
class AdvisorChatEngine {
  AdvisorChatEngine._();

  static const List<String> quickPrompts = [
    'How much did I spend this month?',
    'What is my remaining budget?',
    'How can I save more?',
    'Which category is highest?',
    'What is my balance?',
    'Give me a summary',
  ];

  static String reply(
    String rawQuery,
    ChatFinancialSnapshot data, {
    DateTime? now,
  }) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return 'Type a question about your expenses, budget, balance, or savings and I will check your saved records.';
    }

    final ref = now ?? DateTime.now();
    final monthName = AppDateUtils.formatDisplayMonth(data.monthKey);
    final remainingDays =
        AppDateUtils.remainingDaysIncludingToday(data.monthKey, now: ref);
    final savingsPaise = data.monthlyIncomePaise - data.monthlyExpensePaise;

    // 1. Greeting / help
    if (_matchesAny(q, [
      'hi',
      'hello',
      'hey',
      'good morning',
      'good afternoon',
      'good evening',
      'help',
      'what can you do',
    ]) && q.split(RegExp(r'\s+')).length <= 5) {
      return 'Hello! I am your offline Smart Spend AI assistant.\n\n'
          'I read your local SQLite records for $monthName. Try asking:\n'
          '• "What is my balance?"\n'
          '• "How much did I spend on Food?"\n'
          '• "What is my remaining budget?"\n'
          '• "How much should I spend per day?"\n'
          '• "How can I save more?"';
    }

    // 2. Check if the user asked about a specific category by name
    final matchedCategory = _findMentionedCategory(q, data);
    if (matchedCategory != null) {
      return _buildCategoryReply(matchedCategory, data, monthName);
    }

    // 3. No data at all guard
    final hasAnyData = data.monthlyIncomePaise > 0 ||
        data.monthlyExpensePaise > 0 ||
        data.totalExpenseRecords > 0 ||
        data.overallBudgetPaise != null;
    if (!hasAnyData) {
      return 'You do not have any transactions or budgets saved yet.\n\n'
          'Tap the + Add button to record your first income or expense, or set a monthly budget. Once you add data, I can calculate exact totals and advice for you!';
    }

    // 4. Recent / latest transactions
    if (_matchesAny(q, ['recent', 'latest', 'last transaction', 'last expense'])) {
      if (data.recentTransactions.isEmpty) {
        return 'No transactions have been recorded yet.';
      }
      final items = data.recentTransactions.take(4).map((t) {
        final sign = t.type == 'income' ? '+' : '-';
        final cat = t.categoryName ?? 'Other';
        final note = t.note.isNotEmpty ? ' (${t.note})' : '';
        return '• $cat$note: $sign${MoneyUtils.formatPaise(t.amountPaise)} on ${t.date}';
      }).join('\n');
      return 'Here are your most recent transactions:\n$items';
    }

    // 5. Full summary / overview / report
    if (_matchesAny(q, ['summary', 'overview', 'report', 'status', 'how am i doing'])) {
      final budgetLine = _budgetSummaryLine(data, remainingDays);
      final topCat = _topCategory(data.categoryExpensesPaise);
      final topLine = topCat == null
          ? 'Top category: None yet'
          : 'Top category: ${topCat.key} (${MoneyUtils.formatPaise(topCat.value)})';
      return 'Here is your $monthName summary:\n'
          '• Overall balance: ${MoneyUtils.formatPaise(data.overallBalancePaise)}\n'
          '• Income: ${MoneyUtils.formatPaise(data.monthlyIncomePaise)}\n'
          '• Expenses: ${MoneyUtils.formatPaise(data.monthlyExpensePaise)}\n'
          '• Net savings: ${MoneyUtils.formatPaise(savingsPaise)}\n'
          '• $budgetLine\n'
          '• $topLine';
    }

    // 6. Safe daily spend / budget remaining / budget questions
    if (_matchesAny(q, [
      'budget',
      'limit',
      'daily spend',
      'per day',
      'each day',
      'overspent',
      'over budget',
      'safe daily',
    ])) {
      final budget = data.overallBudgetPaise;
      if (budget == null || budget <= 0) {
        return 'You have not set an overall monthly budget for $monthName yet.\n\n'
            'So far you spent ${MoneyUtils.formatPaise(data.monthlyExpensePaise)}. '
            'Open Budgets from the Dashboard to set a limit and unlock safe daily spend tracking.';
      }
      final left = budget - data.monthlyExpensePaise;
      final pct = (data.monthlyExpensePaise / budget) * 100.0;
      if (left < 0) {
        return 'You have exceeded your $monthName budget of ${MoneyUtils.formatPaise(budget)}.\n'
            '• Spent: ${MoneyUtils.formatPaise(data.monthlyExpensePaise)} (${pct.toStringAsFixed(0)}%)\n'
            '• Overspent by: ${MoneyUtils.formatPaise(left.abs())}\n\n'
            'Try sticking to essentials only for the remaining $remainingDays day(s).';
      }
      final safeDaily = remainingDays > 0 ? (left ~/ remainingDays) : left;
      final statusNote = pct >= 80
          ? 'Heads up — you are near your limit!'
          : 'You are within your budget.';
      return '$statusNote\n'
          '• Budget: ${MoneyUtils.formatPaise(budget)}\n'
          '• Spent: ${MoneyUtils.formatPaise(data.monthlyExpensePaise)} (${pct.toStringAsFixed(0)}%)\n'
          '• Remaining: ${MoneyUtils.formatPaise(left)}\n'
          '• Safe daily spend: ${MoneyUtils.formatPaise(safeDaily)}/day ($remainingDays day(s) left incl. today)';
    }

    // 7. Savings & tips
    if (_matchesAny(q, [
      'save',
      'saving',
      'savings',
      'tip',
      'tips',
      'advice',
      'reduce',
      'cut',
      'spend less',
    ])) {
      final topCat = _topCategory(data.categoryExpensesPaise);
      final buffer = StringBuffer();
      if (data.monthlyIncomePaise > 0) {
        final pct = (savingsPaise / data.monthlyIncomePaise) * 100.0;
        final target = (data.monthlyIncomePaise * 0.10).round();
        buffer.writeln(
          'Your $monthName savings are ${MoneyUtils.formatPaise(savingsPaise)} (${pct.toStringAsFixed(1)}% of ${MoneyUtils.formatPaise(data.monthlyIncomePaise)} income).',
        );
        if (savingsPaise < target) {
          final gap = target - savingsPaise;
          buffer.writeln(
            'You need ${MoneyUtils.formatPaise(gap)} more to hit a 10% savings goal (${MoneyUtils.formatPaise(target)}).',
          );
        } else {
          buffer.writeln(
            'Great job! You are already above the 10% student savings target (${MoneyUtils.formatPaise(target)}).',
          );
        }
      } else {
        buffer.writeln(
          'No income is recorded for $monthName yet, so I cannot calculate a savings percentage.',
        );
      }
      if (topCat != null && topCat.value > 0) {
        final cut10 = (topCat.value * 0.10).round();
        buffer.write(
          '\nQuick win: ${topCat.key} is your biggest expense (${MoneyUtils.formatPaise(topCat.value)}). '
          'Cutting it by 10% would save about ${MoneyUtils.formatPaise(cut10)}.',
        );
      }
      return buffer.toString();
    }

    // 8. Highest / top category / breakdown
    if (_matchesAny(q, [
      'highest',
      'biggest',
      'most',
      'top',
      'breakdown',
      'categories',
      'category',
      'where',
    ])) {
      if (data.categoryExpensesPaise.isEmpty) {
        return 'No expenses have been recorded in $monthName yet.';
      }
      final sorted = data.categoryExpensesPaise.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final lines = sorted.take(4).map((e) {
        final share = data.monthlyExpensePaise > 0
            ? (e.value / data.monthlyExpensePaise) * 100.0
            : 0.0;
        return '• ${e.key}: ${MoneyUtils.formatPaise(e.value)} (${share.toStringAsFixed(0)}%)';
      }).join('\n');
      return 'Your top spending categories in $monthName:\n$lines';
    }

    // 9. Compare with last month
    if (_matchesAny(q, ['last month', 'previous month', 'compare', 'trend'])) {
      if (data.lastMonthSameDaysExpensesPaise.isEmpty) {
        return 'I do not have enough spending data from last month to compare yet.';
      }
      final prevTotal = data.lastMonthSameDaysExpensesPaise.values
          .fold<int>(0, (sum, v) => sum + v);
      if (prevTotal == 0) {
        return 'No expenses were recorded for the same days last month.';
      }
      final diff = data.monthlyExpensePaise - prevTotal;
      final word = diff > 0 ? 'more' : (diff < 0 ? 'less' : 'the same');
      return 'Comparison with the same days last month:\n'
          '• This month: ${MoneyUtils.formatPaise(data.monthlyExpensePaise)}\n'
          '• Last month: ${MoneyUtils.formatPaise(prevTotal)}\n'
          '• You spent ${MoneyUtils.formatPaise(diff.abs())} $word so far.';
    }

    // 10. Today's spending
    if (_matchesAny(q, ['today'])) {
      return 'Today you have spent ${MoneyUtils.formatPaise(data.todayExpensePaise)}.';
    }

    // 11. Weekly spending
    if (_matchesAny(q, ['week', '7 days', 'seven days'])) {
      return 'In the last 7 days, your total expenses are ${MoneyUtils.formatPaise(data.weekExpensePaise)}.';
    }

    // 12. Income questions
    if (_matchesAny(q, ['income', 'earned', 'allowance', 'received', 'salary'])) {
      return 'Your recorded income for $monthName is ${MoneyUtils.formatPaise(data.monthlyIncomePaise)}.\n'
          'Your overall balance across all records is ${MoneyUtils.formatPaise(data.overallBalancePaise)}.';
    }

    // 13. Balance questions
    if (_matchesAny(q, ['balance', 'have left', 'how much do i have', 'money left'])) {
      return 'Your overall balance (all income minus all expenses) is ${MoneyUtils.formatPaise(data.overallBalancePaise)}.\n'
          'For $monthName: Income ${MoneyUtils.formatPaise(data.monthlyIncomePaise)} − Expenses ${MoneyUtils.formatPaise(data.monthlyExpensePaise)}.';
    }

    // 14. General spending / expense questions
    if (_matchesAny(q, ['spend', 'spent', 'expense', 'expenses', 'cost'])) {
      final topCat = _topCategory(data.categoryExpensesPaise);
      final topNote = topCat == null
          ? ''
          : '\nTop category: ${topCat.key} (${MoneyUtils.formatPaise(topCat.value)}).';
      return 'Your total expenses for $monthName are ${MoneyUtils.formatPaise(data.monthlyExpensePaise)}.\n'
          '• Today: ${MoneyUtils.formatPaise(data.todayExpensePaise)}\n'
          '• Last 7 days: ${MoneyUtils.formatPaise(data.weekExpensePaise)}$topNote';
    }

    // 15. Fallback
    return 'I did not quite catch that, because I work offline using your Smart Spend AI records.\n\n'
        'Try asking something like:\n'
        '• "How much did I spend this month?"\n'
        '• "What is my remaining budget?"\n'
        '• "How much did I spend on Food?"\n'
        '• "How can I save more?"\n'
        '• "Give me a summary"';
  }

  static String? _findMentionedCategory(String q, ChatFinancialSnapshot data) {
    final allNames = <String>{
      ...data.categoryExpensesPaise.keys,
      ...data.categoryBudgetsPaise.keys,
      ...data.lastMonthSameDaysExpensesPaise.keys,
    };
    for (final name in allNames) {
      final lower = name.toLowerCase();
      if (lower == 'other') continue;
      if (RegExp('\\b${RegExp.escape(lower)}\\b').hasMatch(q)) {
        return name;
      }
    }
    return null;
  }

  static String _buildCategoryReply(
    String category,
    ChatFinancialSnapshot data,
    String monthName,
  ) {
    final spent = data.categoryExpensesPaise[category] ?? 0;
    final budget = data.categoryBudgetsPaise[category];
    final prev = data.lastMonthSameDaysExpensesPaise[category] ?? 0;
    final share = data.monthlyExpensePaise > 0
        ? (spent / data.monthlyExpensePaise) * 100.0
        : 0.0;

    final buffer = StringBuffer();
    buffer.write(
      'You spent ${MoneyUtils.formatPaise(spent)} on $category in $monthName (${share.toStringAsFixed(0)}% of monthly expenses).',
    );
    if (budget != null && budget > 0) {
      final left = budget - spent;
      buffer.write(
        left >= 0
            ? '\n• Category budget: ${MoneyUtils.formatPaise(budget)} (${MoneyUtils.formatPaise(left)} remaining)'
            : '\n• Category budget: ${MoneyUtils.formatPaise(budget)} (exceeded by ${MoneyUtils.formatPaise(left.abs())})',
      );
    }
    if (prev > 0) {
      final diff = spent - prev;
      final word = diff > 0 ? 'more' : (diff < 0 ? 'less' : 'the same');
      buffer.write(
        '\n• Compared to same days last month (${MoneyUtils.formatPaise(prev)}): ${MoneyUtils.formatPaise(diff.abs())} $word.',
      );
    }
    return buffer.toString();
  }

  static String _budgetSummaryLine(ChatFinancialSnapshot data, int remainingDays) {
    final budget = data.overallBudgetPaise;
    if (budget == null || budget <= 0) {
      return 'Budget: Not set';
    }
    final left = budget - data.monthlyExpensePaise;
    final pct = (data.monthlyExpensePaise / budget) * 100.0;
    if (left < 0) {
      return 'Budget: ${pct.toStringAsFixed(0)}% used (over by ${MoneyUtils.formatPaise(left.abs())})';
    }
    final safeDaily = remainingDays > 0 ? (left ~/ remainingDays) : left;
    return 'Budget: ${pct.toStringAsFixed(0)}% used, ${MoneyUtils.formatPaise(left)} left (${MoneyUtils.formatPaise(safeDaily)}/day safe)';
  }

  static MapEntry<String, int>? _topCategory(Map<String, int> expenses) {
    if (expenses.isEmpty) return null;
    return expenses.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  static bool _matchesAny(String q, List<String> keywords) {
    for (final k in keywords) {
      if (q.contains(k)) return true;
    }
    return false;
  }
}
