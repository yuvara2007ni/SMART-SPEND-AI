import 'package:flutter_test/flutter_test.dart';
import 'package:smart_spend_ai/core/utils/advisor_chat_engine.dart';

void main() {
  const sampleSnapshot = ChatFinancialSnapshot(
    monthKey: '2026-12',
    overallBalancePaise: 434100, // ₹4,341
    monthlyIncomePaise: 800000, // ₹8,000
    monthlyExpensePaise: 365900, // ₹3,659
    todayExpensePaise: 12000, // ₹120
    weekExpensePaise: 65900, // ₹659
    overallBudgetPaise: 600000, // ₹6,000
    categoryBudgetsPaise: {'Food': 200000},
    categoryExpensesPaise: {
      'Rent': 300000,
      'Recharge': 29900,
      'Stationery': 18000,
      'Food': 12000,
      'Travel': 6000,
    },
    lastMonthSameDaysExpensesPaise: {'Food': 10000},
    totalExpenseRecords: 5,
    recentTransactions: [],
  );

  group('AdvisorChatEngine', () {
    test('answers balance question using exact snapshot figures', () {
      final reply = AdvisorChatEngine.reply(
        'What is my balance?',
        sampleSnapshot,
        now: DateTime(2026, 12, 12),
      );
      expect(reply, contains('₹4,341'));
    });

    test('answers remaining budget and safe daily spend', () {
      final reply = AdvisorChatEngine.reply(
        'What is my remaining budget?',
        sampleSnapshot,
        now: DateTime(2026, 12, 12),
      );
      expect(reply, contains('₹2,341'));
      expect(reply, contains('Safe daily spend'));
    });

    test('answers category-specific question with category budget', () {
      final reply = AdvisorChatEngine.reply(
        'How much did I spend on Food?',
        sampleSnapshot,
        now: DateTime(2026, 12, 12),
      );
      expect(reply, contains('Food'));
      expect(reply, contains('₹120'));
      expect(reply, contains('₹2,000'));
    });

    test('answers savings question and suggests top category trim', () {
      final reply = AdvisorChatEngine.reply(
        'How can I save more?',
        sampleSnapshot,
        now: DateTime(2026, 12, 12),
      );
      expect(reply, contains('₹4,341'));
      expect(reply, contains('Rent'));
    });

    test('handles empty data cleanly', () {
      const empty = ChatFinancialSnapshot(
        monthKey: '2026-12',
        overallBalancePaise: 0,
        monthlyIncomePaise: 0,
        monthlyExpensePaise: 0,
        todayExpensePaise: 0,
        weekExpensePaise: 0,
        overallBudgetPaise: null,
        categoryBudgetsPaise: {},
        categoryExpensesPaise: {},
        lastMonthSameDaysExpensesPaise: {},
        totalExpenseRecords: 0,
        recentTransactions: [],
      );
      final reply = AdvisorChatEngine.reply('How much did I spend?', empty);
      expect(reply, contains('do not have any transactions'));
    });

    test('returns helpful fallback on unknown query', () {
      final reply = AdvisorChatEngine.reply('tell me a joke', sampleSnapshot);
      expect(reply, contains('Try asking'));
    });
  });
}
