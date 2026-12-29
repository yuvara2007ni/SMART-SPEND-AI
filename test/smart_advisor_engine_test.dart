import 'package:flutter_test/flutter_test.dart';
import 'package:smart_spend_ai/core/utils/smart_advisor_engine.dart';

void main() {
  group('SmartAdvisorEngine', () {
    test('handles empty history gracefully', () {
      final tips = SmartAdvisorEngine.evaluate(
        monthKey: '2026-12',
        totalIncomePaise: 0,
        totalExpensePaise: 0,
        overallBudgetPaise: null,
        categoryExpensesPaise: {},
        lastMonthSameDaysExpensesPaise: {},
        totalExpenseRecords: 0,
        now: DateTime(2026, 12, 10),
      );
      expect(tips.first.ruleId, 'INFO-EMPTY');
    });

    test('flags projected overspend after day 5 and computes safe daily spend', () {
      final tips = SmartAdvisorEngine.evaluate(
        monthKey: '2026-12',
        totalIncomePaise: 800000,
        totalExpensePaise: 360000, // ₹3,600 in 12 days -> projected ₹9,300
        overallBudgetPaise: 600000, // ₹6,000 budget
        categoryExpensesPaise: {'Food': 150000, 'Rent': 210000},
        lastMonthSameDaysExpensesPaise: {},
        totalExpenseRecords: 10,
        now: DateTime(2026, 12, 12),
      );
      final ids = tips.map((t) => t.ruleId).toList();
      expect(ids, contains('SA-PROJ'));
      expect(ids, contains('SA-SHARE')); // Rent is > 35%
    });

    test('flags category >= 25% higher than same days last month', () {
      final tips = SmartAdvisorEngine.evaluate(
        monthKey: '2026-12',
        totalIncomePaise: 1000000,
        totalExpensePaise: 250000,
        overallBudgetPaise: 800000,
        categoryExpensesPaise: {'Food': 150000},
        lastMonthSameDaysExpensesPaise: {'Food': 100000}, // +50%
        totalExpenseRecords: 8,
        now: DateTime(2026, 12, 10),
      );
      expect(tips.any((t) => t.ruleId == 'SA-MOM'), isTrue);
    });

    test('flags savings under 10% when income > 0 and skips when income is 0', () {
      final lowSavings = SmartAdvisorEngine.evaluate(
        monthKey: '2026-12',
        totalIncomePaise: 500000,
        totalExpensePaise: 470000, // 6% savings
        overallBudgetPaise: 500000,
        categoryExpensesPaise: {'Food': 470000},
        lastMonthSameDaysExpensesPaise: {},
        totalExpenseRecords: 5,
        now: DateTime(2026, 12, 15),
      );
      expect(lowSavings.any((t) => t.ruleId == 'SA-SAVINGS'), isTrue);

      final zeroIncome = SmartAdvisorEngine.evaluate(
        monthKey: '2026-12',
        totalIncomePaise: 0,
        totalExpensePaise: 200000,
        overallBudgetPaise: 500000,
        categoryExpensesPaise: {'Food': 200000},
        lastMonthSameDaysExpensesPaise: {},
        totalExpenseRecords: 3,
        now: DateTime(2026, 12, 15),
      );
      expect(zeroIncome.any((t) => t.ruleId == 'SA-SAVINGS'), isFalse);
    });
  });
}
