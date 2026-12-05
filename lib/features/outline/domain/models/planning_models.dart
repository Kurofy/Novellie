class TimelineEventModel {
  final String id;
  final String novelId;
  final String? periodId;
  final String title;
  final String? description;
  final String? dateText;
  final double sortKey;
  final String? notes;
  final String? color;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TimelineEventModel({
    required this.id,
    required this.novelId,
    this.periodId,
    required this.title,
    this.description,
    this.dateText,
    required this.sortKey,
    this.notes,
    this.color,
    required this.createdAt,
    required this.updatedAt,
  });

  TimelineEventModel copyWith({
    String? id,
    String? novelId,
    String? periodId,
    String? title,
    String? description,
    String? dateText,
    double? sortKey,
    String? notes,
    String? color,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TimelineEventModel(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      periodId: periodId ?? this.periodId,
      title: title ?? this.title,
      description: description ?? this.description,
      dateText: dateText ?? this.dateText,
      sortKey: sortKey ?? this.sortKey,
      notes: notes ?? this.notes,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'periodId': periodId,
      'title': title,
      'description': description,
      'dateText': dateText,
      'sortKey': sortKey,
      'notes': notes,
      'color': color,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory TimelineEventModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return TimelineEventModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      periodId: json['periodId'] as String?,
      title: (json['title'] as String?) ?? 'Untitled Event',
      description: json['description'] as String?,
      dateText: json['dateText'] as String?,
      sortKey: (json['sortKey'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String?,
      color: json['color'] as String?,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}

class SceneCardModel {
  final String id;
  final String novelId;
  final String? arcId;
  final String? chapterId;
  final String title;
  final String? purpose;
  final String status;
  final String? dramaticQuestion;
  final String? openingValue;
  final String? closingValue;
  final String? desiredOutcome;
  final String? notes;
  final int position;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SceneCardModel({
    required this.id,
    required this.novelId,
    this.arcId,
    this.chapterId,
    required this.title,
    this.purpose,
    this.status = 'planned',
    this.dramaticQuestion,
    this.openingValue,
    this.closingValue,
    this.desiredOutcome,
    this.notes,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
  });

  SceneCardModel copyWith({
    String? id,
    String? novelId,
    String? arcId,
    String? chapterId,
    String? title,
    String? purpose,
    String? status,
    String? dramaticQuestion,
    String? openingValue,
    String? closingValue,
    String? desiredOutcome,
    String? notes,
    int? position,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SceneCardModel(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      arcId: arcId ?? this.arcId,
      chapterId: chapterId ?? this.chapterId,
      title: title ?? this.title,
      purpose: purpose ?? this.purpose,
      status: status ?? this.status,
      dramaticQuestion: dramaticQuestion ?? this.dramaticQuestion,
      openingValue: openingValue ?? this.openingValue,
      closingValue: closingValue ?? this.closingValue,
      desiredOutcome: desiredOutcome ?? this.desiredOutcome,
      notes: notes ?? this.notes,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'arcId': arcId,
      'chapterId': chapterId,
      'title': title,
      'purpose': purpose,
      'status': status,
      'dramaticQuestion': dramaticQuestion,
      'openingValue': openingValue,
      'closingValue': closingValue,
      'desiredOutcome': desiredOutcome,
      'notes': notes,
      'position': position,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory SceneCardModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return SceneCardModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      arcId: json['arcId'] as String?,
      chapterId: json['chapterId'] as String?,
      title: (json['title'] as String?) ?? 'Untitled Scene',
      purpose: json['purpose'] as String?,
      status: (json['status'] as String?) ?? 'planned',
      dramaticQuestion: json['dramaticQuestion'] as String?,
      openingValue: json['openingValue'] as String?,
      closingValue: json['closingValue'] as String?,
      desiredOutcome: json['desiredOutcome'] as String?,
      notes: json['notes'] as String?,
      position: (json['position'] as num?)?.toInt() ?? 0,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}
