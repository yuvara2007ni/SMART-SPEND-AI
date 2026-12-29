import '../constants/app_constants.dart';
import '../utils/date_utils_ext.dart';
import '../utils/money_utils.dart';

/// Input validation rules matching SRS Section 11.1.
class AppValidators {
  AppValidators._();

  static String? validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter an amount';
    }
    final paise = MoneyUtils.parseRupeesToPaise(value);
    if (paise == null || paise <= 0) {
      return 'Enter a valid amount above 0';
    }
    if (paise > AppConstants.maxAmountPaise) {
      return 'Amount is too large';
    }
    return null;
  }

  static String? validateCategory(int? categoryId) {
    if (categoryId == null) {
      return 'Choose a category';
    }
    return null;
  }

  static String? validateDate(DateTime? date) {
    if (date == null) {
      return 'Choose a date';
    }
    if (AppDateUtils.isFutureDate(date)) {
      return 'Date cannot be in the future';
    }
    return null;
  }

  static String? validateNote(String? value) {
    if (value != null && value.length > AppConstants.maxNoteLength) {
      return 'Note must be ${AppConstants.maxNoteLength} characters or fewer';
    }
    return null;
  }

  static String? validateCategoryName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty || trimmed.length > AppConstants.maxCategoryNameLength) {
      return 'Enter a name (1 to ${AppConstants.maxCategoryNameLength} characters)';
    }
    return null;
  }
}
