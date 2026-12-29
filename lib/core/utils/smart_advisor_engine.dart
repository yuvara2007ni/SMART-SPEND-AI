import '../../data/models/advisor_tip.dart';
import '../constants/app_constants.dart';
import 'date_utils_ext.dart';
import 'money_utils.dart';

/// Deterministic, rule-based Smart Advisor (no machine learning).
/// Every suggestion includes the exact figures behind it.
class SmartAdvisorEngine {
  SmartAdvisorEngine._();

  static List<AdvisorTip> evaluate({
    required String monthKey,
    required int totalIncomePaise,
    required int totalExpensePaise,
    required int? overallBudgetPaise,
    required Map<String, int> categoryExpensesPaise,
    required Map<String, int> lastMonthSameDaysExpensesPaise,
    required int totalExpenseRecords,
    DateTime? now,
  }) {
    final tips = <AdvisorTip>[];
    final ref = now ?? DateTime.now();
    final daysInMonth = AppDateUtils.daysInMonth(monthKey);
    final daysElapsed = AppDateUtils.daysElapsedInMonth(monthKey, now: ref);
    final remainingDays =
        AppDateUtils.remainingDaysIncludingToday(monthKey, now: ref);

    // Handle no history yet
    if (totalIncomePaise == 0 && totalExpensePaise == 0 && totalExpenseRecords == 0) {
      return const [
        AdvisorTip(
          ruleId: 'INFO-EMPTY',
          title: 'Add a few records to unlock advice',
          message:
              'Smart Advisor needs income, expenses, or a monthly budget before it can calculate tips.',
          figuresUsed: 'Income: ₹0 | Expenses: ₹0 | Transactions: 0',
          priority: 10,
          severity: 'info',
        ),
      ];
    }

    // Budget-based rules
    if (overallBudgetPaise == null || overallBudgetPaise <= 0) {
      tips.add(
        AdvisorTip(
          ruleId: 'INFO-NO-BUDGET',
          title: 'Set a monthly budget',
          message:
              'Add an overall budget for ${AppDateUtils.formatDisplayMonth(monthKey)} to get projected spend warnings and your safe daily spend.',
          figuresUsed:
              'Spent so far: ${MoneyUtils.formatPaise(totalExpensePaise)} | Budget: Not set',
          priority: 4,
          severity: 'info',
        ),
      );
    } else {
      final remainingPaise = overallBudgetPaise - totalExpensePaise;
      final pctUsed = (totalExpensePaise / overallBudgetPaise) * 100.0;
      final safeDailyPaise =
          (remainingPaise <= 0 || remainingDays <= 0)
              ? 0
              : (remainingPaise ~/ remainingDays);

      if (pctUsed >= AppConstants.alertLimitPercent) {
        tips.add(
          AdvisorTip(
            ruleId: 'SA-01',
            title: 'Monthly budget exceeded',
            message:
                'You have crossed your budget limit. Stick to essential expenses only for the rest of the month.',
            figuresUsed:
                'Spent: ${MoneyUtils.formatPaise(totalExpensePaise)} | Budget: ${MoneyUtils.formatPaise(overallBudgetPaise)} (${pctUsed.toStringAsFixed(0)}%) | Over by: ${MoneyUtils.formatPaise(remainingPaise.abs())}',
            priority: 1,
            severity: 'danger',
          ),
        );
      } else if (pctUsed >= AppConstants.alertWarningPercent) {
        tips.add(
          AdvisorTip(
            ruleId: 'SA-02',
            title: 'Near your monthly budget',
            message:
                'Keep daily spending at or below ${MoneyUtils.formatPaise(safeDailyPaise)} to stay inside your limit.',
            figuresUsed:
                'Spent: ${MoneyUtils.formatPaise(totalExpensePaise)} / ${MoneyUtils.formatPaise(overallBudgetPaise)} (${pctUsed.toStringAsFixed(0)}%) | Left: ${MoneyUtils.formatPaise(remainingPaise)} | Days left incl. today: $remainingDays',
            priority: 2,
            severity: 'warning',
          ),
        );
      } else {
        // Safe daily spend info when under 80%
        tips.add(
          AdvisorTip(
            ruleId: 'SA-SAFE-DAILY',
            title: 'Safe daily spend: ${MoneyUtils.formatPaise(safeDailyPaise)}',
            message:
                'At your remaining budget, you can spend up to ${MoneyUtils.formatPaise(safeDailyPaise)} per day for the rest of the month.',
            figuresUsed:
                'Remaining: ${MoneyUtils.formatPaise(remainingPaise)} ÷ $remainingDays day(s) incl. today = ${MoneyUtils.formatPaise(safeDailyPaise)}/day',
            priority: 6,
            severity: 'positive',
          ),
        );
      }

      // Projected month spend (only after day 5)
      if (daysElapsed > AppConstants.advisorProjectionMinDay &&
          totalExpensePaise > 0) {
        final projectedPaise =
            ((totalExpensePaise / daysElapsed) * daysInMonth).round();
        if (projectedPaise > overallBudgetPaise &&
            pctUsed < AppConstants.alertLimitPercent) {
          tips.add(
            AdvisorTip(
              ruleId: 'SA-PROJ',
              title: 'On pace to exceed your budget',
              message:
                  'At your current daily pace, you may spend ${MoneyUtils.formatPaise(projectedPaise)} this month. Aim for ${MoneyUtils.formatPaise(safeDailyPaise)}/day.',
              figuresUsed:
                  '${MoneyUtils.formatPaise(totalExpensePaise)} ÷ $daysElapsed days × $daysInMonth days = ${MoneyUtils.formatPaise(projectedPaise)} (budget: ${MoneyUtils.formatPaise(overallBudgetPaise)})',
              priority: 3,
              severity: 'warning',
            ),
          );
        }
      }
    }

    // Category > 35% of monthly expenses
    if (totalExpensePaise > 0) {
      final sortedCats = categoryExpensesPaise.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final entry in sortedCats) {
        final share = (entry.value / totalExpensePaise) * 100.0;
        if (share > AppConstants.advisorCategorySharePercent) {
          final cut10 = (entry.value * 0.10).round();
          tips.add(
            AdvisorTip(
              ruleId: 'SA-SHARE',
              title: '${entry.key} is ${share.toStringAsFixed(0)}% of your spending',
              message:
                  'Cutting ${entry.key} by 10% would save about ${MoneyUtils.formatPaise(cut10)} this month.',
              figuresUsed:
                  '${entry.key}: ${MoneyUtils.formatPaise(entry.value)} ÷ Total expenses: ${MoneyUtils.formatPaise(totalExpensePaise)} = ${share.toStringAsFixed(1)}% (limit: 35%)',
              priority: 4,
              severity: 'warning',
            ),
          );
          break; // Highlight the single highest category above 35%
        }
      }
    }

    // Category up >= 25% vs same number of days last month
    for (final entry in categoryExpensesPaise.entries) {
      final prevPaise = lastMonthSameDaysExpensesPaise[entry.key] ?? 0;
      if (prevPaise <= 0) continue;
      final increasePct = ((entry.value - prevPaise) / prevPaise) * 100.0;
      if (increasePct >= AppConstants.advisorCategoryIncreasePercent) {
        tips.add(
          AdvisorTip(
            ruleId: 'SA-MOM',
            title: '${entry.key} is up ${increasePct.toStringAsFixed(0)}% vs last month',
            message:
                'You spent more on ${entry.key} over the first $daysElapsed day(s) compared with last month.',
            figuresUsed:
                'This month: ${MoneyUtils.formatPaise(entry.value)} | Last month (days 1–$daysElapsed): ${MoneyUtils.formatPaise(prevPaise)} | Increase: +${increasePct.toStringAsFixed(1)}%',
            priority: 5,
            severity: 'warning',
          ),
        );
      }
    }

    // Savings under 10% of income (skip when income is zero)
    if (totalIncomePaise > 0) {
      final savingsPaise = totalIncomePaise - totalExpensePaise;
      final savingsPct = (savingsPaise / totalIncomePaise) * 100.0;
      if (savingsPct < AppConstants.advisorMinSavingsPercent) {
        final targetSavingsPaise = (totalIncomePaise * 0.10).round();
        final gapPaise = targetSavingsPaise - savingsPaise;
        String topCatSuggestion = 'discretionary expenses';
        if (categoryExpensesPaise.isNotEmpty) {
          final topEntry = categoryExpensesPaise.entries
              .reduce((a, b) => a.value >= b.value ? a : b);
          topCatSuggestion = topEntry.key;
        }
        tips.add(
          AdvisorTip(
            ruleId: 'SA-SAVINGS',
            title: 'Savings below 10% of income',
            message:
                'Try trimming ${MoneyUtils.formatPaise(gapPaise)} from $topCatSuggestion to reach a 10% savings goal.',
            figuresUsed:
                'Income: ${MoneyUtils.formatPaise(totalIncomePaise)} | Expenses: ${MoneyUtils.formatPaise(totalExpensePaise)} | Savings: ${MoneyUtils.formatPaise(savingsPaise)} (${savingsPct.toStringAsFixed(1)}%)',
            priority: 5,
            severity: savingsPaise < 0 ? 'danger' : 'warning',
          ),
        );
      }
    }

    if (tips.isEmpty) {
      tips.add(
        AdvisorTip(
          ruleId: 'SA-OK',
          title: 'You are on track',
          message:
              'No overspending rules were triggered for this month. Keep logging your transactions regularly.',
          figuresUsed:
              'Income: ${MoneyUtils.formatPaise(totalIncomePaise)} | Expenses: ${MoneyUtils.formatPaise(totalExpensePaise)}',
          priority: 9,
          severity: 'positive',
        ),
      );
    }

    tips.sort((a, b) => a.priority.compareTo(b.priority));
    return tips;
  }
}
