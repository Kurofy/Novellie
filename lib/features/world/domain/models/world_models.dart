class WorldCategoryModel {
  final String id;
  final String novelId;
  final String key;
  final String name;
  final String? icon;
  final int position;
  final bool isBuiltin;

  const WorldCategoryModel({
    required this.id,
    required this.novelId,
    required this.key,
    required this.name,
    this.icon,
    required this.position,
    this.isBuiltin = false,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'key': key,
      'name': name,
      'icon': icon,
      'position': position,
      'isBuiltin': isBuiltin,
    };
  }

  factory WorldCategoryModel.fromJson(Map<String, dynamic> json) {
    return WorldCategoryModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      key: (json['key'] as String?) ?? 'concepts',
      name: (json['name'] as String?) ?? 'Concepts & Lore',
      icon: json['icon'] as String?,
      position: (json['position'] as num?)?.toInt() ?? 0,
      isBuiltin: json['isBuiltin'] == true,
    );
  }
}

class WorldEntryModel {
  final String id;
  final String novelId;
  final String categoryId;
  final String? parentId;
  final String name;
  final String? subtitle;
  final String? summary;
  final String? coverPath;
  final bool verifiedCanon;
  final DateTime createdAt;
  final DateTime updatedAt;

  const WorldEntryModel({
    required this.id,
    required this.novelId,
    required this.categoryId,
    this.parentId,
    required this.name,
    this.subtitle,
    this.summary,
    this.coverPath,
    this.verifiedCanon = false,
    required this.createdAt,
    required this.updatedAt,
  });

  WorldEntryModel copyWith({
    String? categoryId,
    String? parentId,
    String? name,
    String? subtitle,
    String? summary,
    String? coverPath,
    bool? verifiedCanon,
    DateTime? updatedAt,
  }) {
    return WorldEntryModel(
      id: id,
      novelId: novelId,
      categoryId: categoryId ?? this.categoryId,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      summary: summary ?? this.summary,
      coverPath: coverPath ?? this.coverPath,
      verifiedCanon: verifiedCanon ?? this.verifiedCanon,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson({String? coverAssetPath}) {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'categoryId': categoryId,
      'parentId': parentId,
      'name': name,
      'subtitle': subtitle,
      'summary': summary,
      'coverPath': coverAssetPath ?? coverPath,
      'verifiedCanon': verifiedCanon,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory WorldEntryModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return WorldEntryModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      categoryId: (json['categoryId'] as String?) ?? '',
      parentId: json['parentId'] as String?,
      name: (json['name'] as String?) ?? 'Untitled Entry',
      subtitle: json['subtitle'] as String?,
      summary: json['summary'] as String?,
      coverPath: json['coverPath'] as String?,
      verifiedCanon: json['verifiedCanon'] == true,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}
