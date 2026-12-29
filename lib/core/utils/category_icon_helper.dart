import 'package:flutter/material.dart';

/// Maps category icon names stored in SQLite to Material icons.
class CategoryIconHelper {
  CategoryIconHelper._();

  static const Map<String, IconData> _icons = {
    'restaurant': Icons.restaurant_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'school': Icons.school_rounded,
    'edit_note': Icons.edit_note_rounded,
    'home': Icons.home_rounded,
    'smartphone': Icons.smartphone_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'movie': Icons.movie_rounded,
    'local_hospital': Icons.local_hospital_rounded,
    'category': Icons.category_rounded,
    'account_balance_wallet': Icons.account_balance_wallet_rounded,
    'workspace_premium': Icons.workspace_premium_rounded,
    'work': Icons.work_rounded,
    'card_giftcard': Icons.card_giftcard_rounded,
    'payments': Icons.payments_rounded,
  };

  static IconData fromKey(String? key) =>
      _icons[key] ?? Icons.category_rounded;

  static List<String> get availableKeys => _icons.keys.toList();
}
