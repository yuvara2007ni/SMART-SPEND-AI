import 'package:intl/intl.dart';

/// Pure integer-paise money utilities to avoid floating-point rounding bugs.
class MoneyUtils {
  MoneyUtils._();

  static final NumberFormat _inrWithDecimals = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _inrWhole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  /// Formats integer paise into Indian Rupee format (e.g. 1245000 -> ₹12,450).
  /// Hides `.00` when the value is an exact whole rupee.
  static String formatPaise(int paise, {bool showSign = false}) {
    final isNegative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise / 100.0;
    final formatted =
        (absPaise % 100 == 0) ? _inrWhole.format(rupees) : _inrWithDecimals.format(rupees);

    if (isNegative) return '-$formatted';
    if (showSign && paise > 0) return '+$formatted';
    return formatted;
  }

  /// Parses a user-entered rupee string (e.g. "120.50") into integer paise.
  /// Returns null if the string is invalid, negative, zero, or has > 2 decimals.
  static int? parseRupeesToPaise(String raw) {
    final cleaned = raw.trim().replaceAll(',', '').replaceAll('₹', '');
    if (cleaned.isEmpty) return null;

    final pattern = RegExp(r'^\d+(\.\d{1,2})?$');
    if (!pattern.hasMatch(cleaned)) return null;

    final parts = cleaned.split('.');
    final rupees = int.tryParse(parts[0]);
    if (rupees == null) return null;

    var paise = 0;
    if (parts.length == 2) {
      final frac = parts[1].padRight(2, '0');
      paise = int.tryParse(frac) ?? -1;
      if (paise < 0) return null;
    }

    final total = rupees * 100 + paise;
    return total > 0 ? total : null;
  }

  /// Converts integer paise back to a plain editable text string (e.g. 12500 -> "125").
  static String paiseToInputString(int paise) {
    final rupees = paise ~/ 100;
    final rem = paise % 100;
    if (rem == 0) return '$rupees';
    return '$rupees.${rem.toString().padLeft(2, '0')}';
  }
}
