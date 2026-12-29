/// Represents a budget threshold alert (80% or 100%) logged once per month/budget.
class AlertModel {
  final int? id;
  final String month; // YYYY-MM
  final int? categoryId; // null = overall monthly budget
  final int level; // 80 or 100
  final String message;
  final bool isRead;
  final String createdAt;

  const AlertModel({
    this.id,
    required this.month,
    this.categoryId,
    required this.level,
    required this.message,
    this.isRead = false,
    required this.createdAt,
  });

  factory AlertModel.fromMap(Map<String, Object?> map) {
    return AlertModel(
      id: map['id'] as int?,
      month: map['month'] as String,
      categoryId: map['category_id'] as int?,
      level: map['level'] as int,
      message: map['message'] as String,
      isRead: (map['is_read'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'month': month,
      'category_id': categoryId,
      'level': level,
      'message': message,
      'is_read': isRead ? 1 : 0,
      'created_at': createdAt,
    };
  }
}
