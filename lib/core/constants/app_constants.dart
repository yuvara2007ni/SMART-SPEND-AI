/// Application-wide constants for Smart Spend AI.
class AppConstants {
  AppConstants._();

  static const String appName = 'Smart Spend AI';
  static const String appTagline = 'Intelligent Student Expense Manager';

  // Database
  static const String dbName = 'smart_spend_ai.db';
  static const int dbVersion = 1;

  // Preferences keys
  static const String prefThemeMode = 'theme_mode';
  static const String prefNotificationsEnabled = 'notifications_enabled';

  // Transaction & budget limits
  static const int maxAmountPaise = 1000000000; // ₹1,00,00,000.00
  static const int maxNoteLength = 100;
  static const int maxCategoryNameLength = 30;

  // Budget alert thresholds
  static const int alertWarningPercent = 80;
  static const int alertLimitPercent = 100;

  // Smart Advisor thresholds
  static const int advisorProjectionMinDay = 5;
  static const double advisorCategorySharePercent = 35.0;
  static const double advisorCategoryIncreasePercent = 25.0;
  static const double advisorMinSavingsPercent = 10.0;

  // Default seed categories (FR-15 & FR-16)
  static const List<Map<String, Object>> defaultExpenseCategories = [
    {'name': 'Food', 'icon': 'restaurant', 'color': 0xFF0F766E},
    {'name': 'Travel', 'icon': 'directions_bus', 'color': 0xFF2563EB},
    {'name': 'Education', 'icon': 'school', 'color': 0xFF7C3AED},
    {'name': 'Stationery', 'icon': 'edit_note', 'color': 0xFFD97706},
    {'name': 'Rent', 'icon': 'home', 'color': 0xFF475569},
    {'name': 'Recharge', 'icon': 'smartphone', 'color': 0xFF0891B2},
    {'name': 'Shopping', 'icon': 'shopping_bag', 'color': 0xFFDB2777},
    {'name': 'Entertainment', 'icon': 'movie', 'color': 0xFF9333EA},
    {'name': 'Health', 'icon': 'local_hospital', 'color': 0xFFDC2626},
    {'name': 'Other', 'icon': 'category', 'color': 0xFF64748B},
  ];

  static const List<Map<String, Object>> defaultIncomeCategories = [
    {'name': 'Allowance', 'icon': 'account_balance_wallet', 'color': 0xFF15803D},
    {'name': 'Scholarship', 'icon': 'workspace_premium', 'color': 0xFF0F766E},
    {'name': 'Part-time job', 'icon': 'work', 'color': 0xFF2563EB},
    {'name': 'Gift', 'icon': 'card_giftcard', 'color': 0xFFDB2777},
    {'name': 'Other', 'icon': 'payments', 'color': 0xFF64748B},
  ];
}
