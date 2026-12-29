import 'package:flutter_test/flutter_test.dart';
import 'package:smart_spend_ai/core/utils/money_utils.dart';

void main() {
  group('MoneyUtils', () {
    test('parses valid rupee strings into integer paise', () {
      expect(MoneyUtils.parseRupeesToPaise('120'), 12000);
      expect(MoneyUtils.parseRupeesToPaise('120.5'), 12050);
      expect(MoneyUtils.parseRupeesToPaise('120.50'), 12050);
      expect(MoneyUtils.parseRupeesToPaise('₹1,250.75'), 125075);
    });

    test('rejects invalid, zero, negative, and >2-decimal inputs', () {
      expect(MoneyUtils.parseRupeesToPaise(''), isNull);
      expect(MoneyUtils.parseRupeesToPaise('0'), isNull);
      expect(MoneyUtils.parseRupeesToPaise('0.00'), isNull);
      expect(MoneyUtils.parseRupeesToPaise('-50'), isNull);
      expect(MoneyUtils.parseRupeesToPaise('12.345'), isNull);
      expect(MoneyUtils.parseRupeesToPaise('abc'), isNull);
    });

    test('formats paise with Indian digit grouping', () {
      expect(MoneyUtils.formatPaise(1245000), '₹12,450');
      expect(MoneyUtils.formatPaise(12550), '₹125.50');
      expect(MoneyUtils.formatPaise(-50000), '-₹500');
      expect(MoneyUtils.formatPaise(50000, showSign: true), '+₹500');
    });

    test('converts paise back to editable input string', () {
      expect(MoneyUtils.paiseToInputString(12500), '125');
      expect(MoneyUtils.paiseToInputString(12550), '125.50');
    });
  });
}
