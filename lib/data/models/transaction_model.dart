/// Represents a single income or expense transaction stored in SQLite.
/// Money is always stored as integer paise (`amountPaise`).
class TransactionModel {
  final int? id;
  final String type; // 'income' or 'expense'
  final int amountPaise;
  final int categoryId;
  final String date; // YYYY-MM-DD
  final String note;
  final String createdAt;
  final String updatedAt;

  // Optional joined fields from categories table for display
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;

  const TransactionModel({
    this.id,
    required this.type,
    required this.amountPaise,
    required this.categoryId,
    required this.date,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    return TransactionModel(
      id: map['id'] as int?,
      type: map['type'] as String,
      amountPaise: map['amount_paise'] as int,
      categoryId: map['category_id'] as int,
      date: map['date'] as String,
      note: (map['note'] as String?) ?? '',
      createdAt: map['created_at'] as String,
      updatedAt: (map['updated_at'] as String?) ?? (map['created_at'] as String),
      categoryName: map['category_name'] as String?,
      categoryIcon: map['category_icon'] as String?,
      categoryColor: map['category_color'] as int?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'type': type,
      'amount_paise': amountPaise,
      'category_id': categoryId,
      'date': date,
      'note': note.trim(),
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  TransactionModel copyWith({
    int? id,
    String? type,
    int? amountPaise,
    int? categoryId,
    String? date,
    String? note,
    String? createdAt,
    String? updatedAt,
    String? categoryName,
    String? categoryIcon,
    int? categoryColor,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amountPaise: amountPaise ?? this.amountPaise,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      categoryName: categoryName ?? this.categoryName,
      categoryIcon: categoryIcon ?? this.categoryIcon,
      categoryColor: categoryColor ?? this.categoryColor,
    );
  }
}
