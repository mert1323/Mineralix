enum ClassificationDomain {
  mineral,
  rock;

  String get tableName => switch (this) {
        ClassificationDomain.mineral => 'mineral_classifications',
        ClassificationDomain.rock => 'rock_classifications',
      };
}

/// Hierarchical classification node stored in SQLite (`mineral_classifications`
/// or `rock_classifications`) rather than hardcoded Dart enums.
class ClassificationNode {
  final int? id;
  final ClassificationDomain domain;
  final String name;
  final String nameTr;
  final String slug;
  final int? parentId;
  final String? description;
  final String classificationSystem;
  final String? version;
  final int? sourceId;
  final int sortOrder;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ClassificationNode({
    this.id,
    required this.domain,
    required this.name,
    required this.nameTr,
    required this.slug,
    this.parentId,
    this.description,
    required this.classificationSystem,
    this.version,
    this.sourceId,
    this.sortOrder = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ClassificationNode.fromMap(
    Map<String, Object?> map,
    ClassificationDomain domain,
  ) {
    return ClassificationNode(
      id: map['id'] as int?,
      domain: domain,
      name: map['name'] as String,
      nameTr: map['name_tr'] as String,
      slug: map['slug'] as String,
      parentId: map['parent_id'] as int?,
      description: map['description'] as String?,
      classificationSystem: map['classification_system'] as String,
      version: map['version'] as String?,
      sourceId: map['source_id'] as int?,
      sortOrder: map['sort_order'] as int? ?? 0,
      isActive: (map['is_active'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
