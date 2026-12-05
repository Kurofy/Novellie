import '../../../../l10n/app_localizations.dart';

enum CharacterRole {
  protagonist,
  antagonist,
  deuteragonist,
  supporting,
  minor,
  antiHero,
  morallyGrey;

  String get label {
    switch (this) {
      case CharacterRole.protagonist:
        return 'Protagonist';
      case CharacterRole.antagonist:
        return 'Antagonist';
      case CharacterRole.deuteragonist:
        return 'Deuteragonist';
      case CharacterRole.supporting:
        return 'Supporting';
      case CharacterRole.minor:
        return 'Minor';
      case CharacterRole.antiHero:
        return 'Anti-Hero';
      case CharacterRole.morallyGrey:
        return 'Morally Grey';
    }
  }

  String getLabel([AppLocalizations? l10n]) {
    if (l10n != null) {
      switch (this) {
        case CharacterRole.protagonist:
          return l10n.roleProtagonist;
        case CharacterRole.antagonist:
          return l10n.roleAntagonist;
        case CharacterRole.deuteragonist:
          return 'Deuteragonis';
        case CharacterRole.supporting:
          return l10n.roleSupporting;
        case CharacterRole.minor:
          return l10n.roleMinor;
        case CharacterRole.antiHero:
          return 'Anti-Hero';
        case CharacterRole.morallyGrey:
          return 'Abu-abu Moral';
      }
    }
    return label;
  }

  static CharacterRole fromString(String? value) {
    if (value == null) return CharacterRole.supporting;
    final normalized = value.replaceAll(RegExp(r'[-_\s]'), '').toLowerCase();
    return CharacterRole.values.firstWhere(
      (e) =>
          e.name == value ||
          e.name.toLowerCase() == normalized,
      orElse: () => CharacterRole.supporting,
    );
  }
}

enum CharacterGender {
  male,
  female,
  custom;

  String get label {
    switch (this) {
      case CharacterGender.male:
        return 'Male';
      case CharacterGender.female:
        return 'Female';
      case CharacterGender.custom:
        return 'Custom';
    }
  }

  static CharacterGender fromString(String? value) {
    if (value == null || value.trim().isEmpty) return CharacterGender.custom;
    final normalized = value.trim().toLowerCase();
    if (normalized == 'male' ||
        normalized == 'laki-laki' ||
        normalized == 'pria' ||
        normalized == 'm') {
      return CharacterGender.male;
    }
    if (normalized == 'female' ||
        normalized == 'perempuan' ||
        normalized == 'wanita' ||
        normalized == 'f') {
      return CharacterGender.female;
    }
    return CharacterGender.custom;
  }
}

class CharacterRacePreset {
  static const List<String> presets = [
    'Human',
    'Demon',
    'Elf',
    'Dwarf',
    'Beastfolk',
    'Dragonkin',
    'Angel',
    'Spirit',
    'Undead',
    'Custom',
  ];
}

class CharacterRelationshipModel {
  final String id;
  final String novelId;
  final String characterAId;
  final String characterBId;
  final String? targetCharacterName;
  final String? targetCharacterPortrait;
  final String? targetCharacterGender;
  final String type;
  final String? customLabel;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CharacterRelationshipModel({
    required this.id,
    required this.novelId,
    required this.characterAId,
    required this.characterBId,
    this.targetCharacterName,
    this.targetCharacterPortrait,
    this.targetCharacterGender,
    required this.type,
    this.customLabel,
    this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayType =>
      customLabel != null && customLabel!.trim().isNotEmpty
          ? customLabel!
          : type;

  CharacterRelationshipModel copyWith({
    String? id,
    String? novelId,
    String? characterAId,
    String? characterBId,
    String? targetCharacterName,
    String? targetCharacterPortrait,
    String? targetCharacterGender,
    String? type,
    String? customLabel,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CharacterRelationshipModel(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      characterAId: characterAId ?? this.characterAId,
      characterBId: characterBId ?? this.characterBId,
      targetCharacterName: targetCharacterName ?? this.targetCharacterName,
      targetCharacterPortrait:
          targetCharacterPortrait ?? this.targetCharacterPortrait,
      targetCharacterGender:
          targetCharacterGender ?? this.targetCharacterGender,
      type: type ?? this.type,
      customLabel: customLabel ?? this.customLabel,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'characterAId': characterAId,
      'characterBId': characterBId,
      'type': type,
      'customLabel': customLabel,
      'description': description,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory CharacterRelationshipModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return CharacterRelationshipModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      characterAId: (json['characterAId'] as String?) ?? '',
      characterBId: (json['characterBId'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'related',
      customLabel: json['customLabel'] as String?,
      description: json['description'] as String?,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}

class CharacterModel {
  final String id;
  final String novelId;
  final String name;
  final String? nickname;
  final String? ageText;
  final String? gender;
  final String? race;
  final String? pronouns;
  final CharacterRole role;
  final String moralAlignment;
  final String status;
  final String? appearance;
  final String? personality;
  final String? motivation;
  final String? goal;
  final String? fear;
  final String? secret;
  final String? flaw;
  final String? strengths;
  final String? weaknesses;
  final String? backstory;
  final String? arcType;
  final String? arcSummary;
  final String? portraitPath;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CharacterModel({
    required this.id,
    required this.novelId,
    required this.name,
    this.nickname,
    this.ageText,
    this.gender,
    this.race,
    this.pronouns,
    this.role = CharacterRole.supporting,
    this.moralAlignment = 'unspecified',
    this.status = 'alive',
    this.appearance,
    this.personality,
    this.motivation,
    this.goal,
    this.fear,
    this.secret,
    this.flaw,
    this.strengths,
    this.weaknesses,
    this.backstory,
    this.arcType,
    this.arcSummary,
    this.portraitPath,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  CharacterGender get genderCategory => CharacterGender.fromString(gender);

  String get displayName => nickname != null && nickname!.isNotEmpty
      ? '$name "$nickname"'
      : name;

  CharacterModel copyWith({
    String? name,
    String? nickname,
    String? ageText,
    String? gender,
    String? race,
    String? pronouns,
    CharacterRole? role,
    String? moralAlignment,
    String? status,
    String? appearance,
    String? personality,
    String? motivation,
    String? goal,
    String? fear,
    String? secret,
    String? flaw,
    String? strengths,
    String? weaknesses,
    String? backstory,
    String? arcType,
    String? arcSummary,
    String? portraitPath,
    String? notes,
    DateTime? updatedAt,
  }) {
    return CharacterModel(
      id: id,
      novelId: novelId,
      name: name ?? this.name,
      nickname: nickname ?? this.nickname,
      ageText: ageText ?? this.ageText,
      gender: gender ?? this.gender,
      race: race ?? this.race,
      pronouns: pronouns ?? this.pronouns,
      role: role ?? this.role,
      moralAlignment: moralAlignment ?? this.moralAlignment,
      status: status ?? this.status,
      appearance: appearance ?? this.appearance,
      personality: personality ?? this.personality,
      motivation: motivation ?? this.motivation,
      goal: goal ?? this.goal,
      fear: fear ?? this.fear,
      secret: secret ?? this.secret,
      flaw: flaw ?? this.flaw,
      strengths: strengths ?? this.strengths,
      weaknesses: weaknesses ?? this.weaknesses,
      backstory: backstory ?? this.backstory,
      arcType: arcType ?? this.arcType,
      arcSummary: arcSummary ?? this.arcSummary,
      portraitPath: portraitPath ?? this.portraitPath,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson({String? portraitAssetPath}) {
    return <String, dynamic>{
      'id': id,
      'novelId': novelId,
      'name': name,
      'nickname': nickname,
      'ageText': ageText,
      'gender': gender,
      'race': race,
      'pronouns': pronouns,
      'role': role.name,
      'moralAlignment': moralAlignment,
      'status': status,
      'appearance': appearance,
      'personality': personality,
      'motivation': motivation,
      'goal': goal,
      'fear': fear,
      'secret': secret,
      'flaw': flaw,
      'strengths': strengths,
      'weaknesses': weaknesses,
      'backstory': backstory,
      'arcType': arcType,
      'arcSummary': arcSummary,
      'portraitPath': portraitAssetPath ?? portraitPath,
      'notes': notes,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory CharacterModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw)?.toUtc() ?? now;
      }
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
      return now;
    }

    return CharacterModel(
      id: (json['id'] as String?) ?? '',
      novelId: (json['novelId'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Character',
      nickname: json['nickname'] as String?,
      ageText: json['ageText'] as String?,
      gender: json['gender'] as String?,
      race: json['race'] as String?,
      pronouns: json['pronouns'] as String?,
      role: CharacterRole.fromString(json['role'] as String?),
      moralAlignment: (json['moralAlignment'] as String?) ?? 'unspecified',
      status: (json['status'] as String?) ?? 'alive',
      appearance: json['appearance'] as String?,
      personality: json['personality'] as String?,
      motivation: json['motivation'] as String?,
      goal: json['goal'] as String?,
      fear: json['fear'] as String?,
      secret: json['secret'] as String?,
      flaw: json['flaw'] as String?,
      strengths: json['strengths'] as String?,
      weaknesses: json['weaknesses'] as String?,
      backstory: json['backstory'] as String?,
      arcType: json['arcType'] as String?,
      arcSummary: json['arcSummary'] as String?,
      portraitPath: json['portraitPath'] as String?,
      notes: json['notes'] as String?,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }
}
