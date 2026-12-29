/// Represents a monthly budget. When [categoryId] is null, it is the overall
/// monthly budget; otherwise it applies to that expense category.
class BudgetModel {
  final int? id;
  final String month; // YYYY-MM
  final int? categoryId;
  final int limitPaise;

  // Optional joined field for display
  final String? categoryName;

  const BudgetModel({
    this.id,
    required this.month,
    this.categoryId,
    required this.limitPaise,
    this.categoryName,
  });

  bool get isOverall => categoryId == null;

  factory BudgetModel.fromMap(Map<String, Object?> map) {
    return BudgetModel(
      id: map['id'] as int?,
      month: map['month'] as String,
      categoryId: map['category_id'] as int?,
      limitPaise: map['limit_paise'] as int,
      categoryName: map['category_name'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'month': month,
      'category_id': categoryId,
      'limit_paise': limitPaise,
    };
  }
}
