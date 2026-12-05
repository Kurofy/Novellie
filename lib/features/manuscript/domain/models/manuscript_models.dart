enum ChapterStatus {
  planned,
  drafting,
  drafted,
  revised,
  complete;

  String get label {
    switch (this) {
      case ChapterStatus.planned:
        return 'Planned';
      case ChapterStatus.drafting:
        return 'Drafting';
      case ChapterStatus.drafted:
        return 'Drafted';
      case ChapterStatus.revised:
        return 'Revised';
      case ChapterStatus.complete:
        return 'Complete';
    }
  }

  static ChapterStatus fromString(String? value) {
    if (value == null) return ChapterStatus.planned;
    return ChapterStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ChapterStatus.planned,
    );
  }
}

class VolumeModel {
  final String id;
  final String novelId;
  final String title;
  final String? description;
  final int position;
  final bool collapsed;

  const VolumeModel({
    required this.id,
    required this.novelId,
    required this.title,
    this.description,
    required this.position,
    this.collapsed = false,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'title': title,
      'description': description,
      'position': position,
      'collapsed': collapsed,
    };
  }

  factory VolumeModel.fromJson(Map<String, dynamic> json) {
    return VolumeModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Volume 1',
      description: json['description'] as String?,
      position: (json['position'] as num?)?.toInt() ?? 0,
      collapsed: json['collapsed'] == true,
    );
  }
}

class ArcModel {
  final String id;
  final String novelId;
  final String volumeId;
  final String title;
  final String? description;
  final int position;
  final bool collapsed;

  const ArcModel({
    required this.id,
    required this.novelId,
    required this.volumeId,
    required this.title,
    this.description,
    required this.position,
    this.collapsed = false,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'volumeId': volumeId,
      'title': title,
      'description': description,
      'position': position,
      'collapsed': collapsed,
    };
  }

  factory ArcModel.fromJson(Map<String, dynamic> json) {
    return ArcModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      volumeId: (json['volumeId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Arc 1',
      description: json['description'] as String?,
      position: (json['position'] as num?)?.toInt() ?? 0,
      collapsed: json['collapsed'] == true,
    );
  }
}

class ChapterModel {
  final String id;
  final String novelId;
  final String arcId;
  final String title;
  final int position;
  final int sequenceNumber;
  final ChapterStatus status;
  final int wordCount;
  final String? summary;
  final String? authorNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ChapterModel({
    required this.id,
    required this.novelId,
    required this.arcId,
    required this.title,
    required this.position,
    required this.sequenceNumber,
    this.status = ChapterStatus.planned,
    this.wordCount = 0,
    this.summary,
    this.authorNote,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayTitle =>
      title.isNotEmpty ? title : 'Chapter $sequenceNumber';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'arcId': arcId,
      'title': title,
      'position': position,
      'sequenceNumber': sequenceNumber,
      'status': status.name,
      'wordCount': wordCount,
      'summary': summary,
      'authorNote': authorNote,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ChapterModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return ChapterModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      arcId: (json['arcId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      position: (json['position'] as num?)?.toInt() ?? 0,
      sequenceNumber: (json['sequenceNumber'] as num?)?.toInt() ?? 1,
      status: ChapterStatus.fromString(json['status'] as String?),
      wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
      summary: json['summary'] as String?,
      authorNote: json['authorNote'] as String?,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}

class ChapterContentModel {
  final String chapterId;
  final String deltaJson;
  final String plainText;
  final int wordCount;
  final int charCount;
  final int formatVersion;
  final DateTime updatedAt;

  const ChapterContentModel({
    required this.chapterId,
    required this.deltaJson,
    required this.plainText,
    required this.wordCount,
    required this.charCount,
    this.formatVersion = 1,
    required this.updatedAt,
  });

  static const defaultDelta = '[{"insert":"\\n"}]';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'chapterId': chapterId,
      'deltaJson': deltaJson,
      'plainText': plainText,
      'wordCount': wordCount,
      'charCount': charCount,
      'formatVersion': formatVersion,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ChapterContentModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final rawUpdated = json['updatedAt'];
    final updatedAt = rawUpdated is String
        ? (DateTime.tryParse(rawUpdated)?.toUtc() ?? now)
        : rawUpdated is int
            ? DateTime.fromMillisecondsSinceEpoch(rawUpdated, isUtc: true)
            : now;

    return ChapterContentModel(
      chapterId: (json['chapterId'] as String?) ?? (json['id'] as String?) ?? '',
      deltaJson: (json['deltaJson'] as String?) ?? defaultDelta,
      plainText: (json['plainText'] as String?) ?? '',
      wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
      charCount: (json['charCount'] as num?)?.toInt() ?? 0,
      formatVersion: (json['formatVersion'] as num?)?.toInt() ?? 1,
      updatedAt: updatedAt,
    );
  }
}
