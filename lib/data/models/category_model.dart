/// Represents an income or expense category stored in SQLite.
class CategoryModel {
  final int? id;
  final String name;
  final String type; // 'income' or 'expense'
  final String icon;
  final int color;
  final bool isDefault;

  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    this.isDefault = false,
  });

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    return CategoryModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: map['type'] as String,
      icon: map['icon'] as String,
      color: map['color'] as int,
      isDefault: (map['is_default'] as int? ?? 0) == 1,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name.trim(),
      'type': type,
      'icon': icon,
      'color': color,
      'is_default': isDefault ? 1 : 0,
    };
  }
}
