import 'package:flutter_test/flutter_test.dart';
import 'package:smart_spend_ai/core/validators/app_validators.dart';

void main() {
  group('AppValidators', () {
    test('validates amounts properly', () {
      expect(AppValidators.validateAmount(''), isNotNull);
      expect(AppValidators.validateAmount('0'), isNotNull);
      expect(AppValidators.validateAmount('-10'), isNotNull);
      expect(AppValidators.validateAmount('250.50'), isNull);
    });

    test('requires a category', () {
      expect(AppValidators.validateCategory(null), isNotNull);
      expect(AppValidators.validateCategory(1), isNull);
    });

    test('rejects future dates', () {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(AppValidators.validateDate(tomorrow), isNotNull);
      expect(AppValidators.validateDate(DateTime.now()), isNull);
    });

    test('enforces note max length', () {
      expect(AppValidators.validateNote('a' * 101), isNotNull);
      expect(AppValidators.validateNote('Lunch'), isNull);
    });
  });
}
