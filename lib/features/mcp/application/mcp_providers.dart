import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme.dart';
import '../../../shared/utils/word_counter.dart';
import '../../characters/application/character_providers.dart';
import '../../characters/domain/models/character_model.dart';
import '../../manuscript/application/manuscript_providers.dart';
import '../../manuscript/domain/models/manuscript_models.dart';
import '../../novels/application/novel_providers.dart';
import '../../novels/domain/models/novel_model.dart';
import '../../outline/application/planning_providers.dart';
import '../../settings/application/settings_providers.dart';
import '../../world/application/world_providers.dart';
import '../data/services/mcp_server_service.dart';
import '../domain/models/mcp_config_model.dart';

enum McpServerStatus {
  stopped,
  starting,
  running,
  error,
}

class McpServerState {
  final McpServerStatus status;
  final McpConfig config;
  final String displayHost;
  final int? activePort;
  final String? errorMessage;
  final int requestCount;
  final String? lastMethod;

  const McpServerState({
    required this.status,
    required this.config,
    this.displayHost = '127.0.0.1',
    this.activePort,
    this.errorMessage,
    this.requestCount = 0,
    this.lastMethod,
  });

  bool get isRunning => status == McpServerStatus.running;
  bool get isStarting => status == McpServerStatus.starting;

  String get endpointUrl => config
      .copyWith(port: activePort ?? config.port)
      .endpointUrl(hostOverride: displayHost);

  String get clientConfigJson => config
      .copyWith(port: activePort ?? config.port)
      .toClientConfigJson(hostOverride: displayHost);

  McpServerState copyWith({
    McpServerStatus? status,
    McpConfig? config,
    String? displayHost,
    int? activePort,
    bool clearActivePort = false,
    String? errorMessage,
    bool clearError = false,
    int? requestCount,
    String? lastMethod,
  }) {
    return McpServerState(
      status: status ?? this.status,
      config: config ?? this.config,
      displayHost: displayHost ?? this.displayHost,
      activePort: clearActivePort ? null : (activePort ?? this.activePort),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      requestCount: requestCount ?? this.requestCount,
      lastMethod: lastMethod ?? this.lastMethod,
    );
  }
}

class NovellieMcpToolHandler implements McpToolHandler {
  final Ref _ref;

  NovellieMcpToolHandler(this._ref);

  @override
  Future<Map<String, dynamic>> listNovels() async {
    final repo = _ref.read(novelRepositoryProvider);
    final novels = await repo.getNovels();
    return <String, dynamic>{
      'novels': novels.map(_novelSummary).toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> getNovel(String novelId) async {
    final repo = _ref.read(novelRepositoryProvider);
    final novel = await repo.getNovel(novelId);
    if (novel == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Novel not found: $novelId',
      );
    }
    return _novelDetail(novel);
  }

  @override
  Future<Map<String, dynamic>> createNovel(Map<String, dynamic> args) async {
    final title = _requireString(args, 'title');
    final repo = _ref.read(novelRepositoryProvider);
    final created = await repo.createNovel(
      title: title,
      subtitle: _optionalString(args, 'subtitle'),
      author: _optionalString(args, 'author'),
      description: _optionalString(args, 'description'),
      genre: _optionalString(args, 'genre'),
      status: NovelStatus.fromString(_optionalString(args, 'status')),
      novelWordTarget: _optionalInt(args, 'novelWordTarget'),
      chapterWordTarget: _optionalInt(args, 'chapterWordTarget'),
    );
    return _novelDetail(created);
  }

  @override
  Future<Map<String, dynamic>> updateNovel(Map<String, dynamic> args) async {
    final novelId = _requireString(args, 'novelId');
    final repo = _ref.read(novelRepositoryProvider);
    final existing = await repo.getNovel(novelId);
    if (existing == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Novel not found: $novelId',
      );
    }

    final statusArg = _optionalString(args, 'status');
    final updated = existing.copyWith(
      title: _optionalString(args, 'title') ?? existing.title,
      subtitle: _optionalString(args, 'subtitle') ?? existing.subtitle,
      author: _optionalString(args, 'author') ?? existing.author,
      description: _optionalString(args, 'description') ?? existing.description,
      genre: _optionalString(args, 'genre') ?? existing.genre,
      status: statusArg != null
          ? NovelStatus.fromString(statusArg)
          : existing.status,
      novelWordTarget:
          _optionalInt(args, 'novelWordTarget') ?? existing.novelWordTarget,
      chapterWordTarget:
          _optionalInt(args, 'chapterWordTarget') ?? existing.chapterWordTarget,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.updateNovel(updated);
    return _novelDetail(updated);
  }

  @override
  Future<Map<String, dynamic>> listChapters(String novelId) async {
    final repo = _ref.read(manuscriptRepositoryProvider);
    final chapters = await repo.watchChapters(novelId).first;
    return <String, dynamic>{
      'novelId': novelId,
      'chapters': chapters
          .map(
            (ch) => <String, dynamic>{
              'id': ch.id,
              'arcId': ch.arcId,
              'title': ch.title,
              'displayTitle': ch.displayTitle,
              'sequenceNumber': ch.sequenceNumber,
              'status': ch.status.name,
              'wordCount': ch.wordCount,
              'summary': ch.summary,
              'updatedAt': ch.updatedAt.toIso8601String(),
            },
          )
          .toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> getChapter(String chapterId) async {
    final repo = _ref.read(manuscriptRepositoryProvider);
    final chapter = await repo.getChapter(chapterId);
    if (chapter == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Chapter not found: $chapterId',
      );
    }
    final content = await repo.getChapterContent(chapterId);
    return <String, dynamic>{
      'id': chapter.id,
      'novelId': chapter.novelId,
      'arcId': chapter.arcId,
      'title': chapter.title,
      'displayTitle': chapter.displayTitle,
      'sequenceNumber': chapter.sequenceNumber,
      'status': chapter.status.name,
      'summary': chapter.summary,
      'authorNote': chapter.authorNote,
      'wordCount': content.wordCount,
      'charCount': content.charCount,
      'plainText': content.plainText,
      'updatedAt': chapter.updatedAt.toIso8601String(),
    };
  }

  @override
  Future<Map<String, dynamic>> createChapter(Map<String, dynamic> args) async {
    final novelId = _requireString(args, 'novelId');
    final repo = _ref.read(manuscriptRepositoryProvider);
    final created = await repo.createChapter(
      novelId,
      arcId: _optionalString(args, 'arcId'),
      title: _optionalString(args, 'title'),
    );
    return <String, dynamic>{
      'id': created.id,
      'novelId': created.novelId,
      'arcId': created.arcId,
      'title': created.title,
      'sequenceNumber': created.sequenceNumber,
      'status': created.status.name,
    };
  }

  @override
  Future<Map<String, dynamic>> updateChapterContent(
    Map<String, dynamic> args,
  ) async {
    final chapterId = _requireString(args, 'chapterId');
    final repo = _ref.read(manuscriptRepositoryProvider);
    final existing = await repo.getChapter(chapterId);
    if (existing == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Chapter not found: $chapterId',
      );
    }

    final titleArg = _optionalString(args, 'title');
    final summaryArg = _optionalString(args, 'summary');
    final statusArg = _optionalString(args, 'status');

    if (titleArg != null || summaryArg != null || statusArg != null) {
      await repo.updateChapter(
        ChapterModel(
          id: existing.id,
          novelId: existing.novelId,
          arcId: existing.arcId,
          title: titleArg ?? existing.title,
          position: existing.position,
          sequenceNumber: existing.sequenceNumber,
          status: statusArg != null
              ? ChapterStatus.fromString(statusArg)
              : existing.status,
          wordCount: existing.wordCount,
          summary: summaryArg ?? existing.summary,
          authorNote: existing.authorNote,
          createdAt: existing.createdAt,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    }

    final rawPlainText = args['plainText'];
    if (rawPlainText != null) {
      if (rawPlainText is! String) {
        throw const McpToolException(
          McpServerService.errInvalidParams,
          'Parameter "plainText" must be a string.',
        );
      }
      // Quill Delta documents must end with a newline character.
      final deltaText =
          rawPlainText.endsWith('\n') ? rawPlainText : '$rawPlainText\n';
      final deltaJson = jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{'insert': deltaText},
      ]);
      final counts = countWordsAndCharacters(rawPlainText);
      await repo.saveChapterContent(
        chapterId,
        deltaJson: deltaJson,
        plainText: rawPlainText,
        wordCount: counts.words,
        charCount: counts.characters,
      );
    }

    return getChapter(chapterId);
  }

  @override
  Future<Map<String, dynamic>> listCharacters(String novelId) async {
    final repo = _ref.read(characterRepositoryProvider);
    final characters = await repo.watchCharacters(novelId).first;
    return <String, dynamic>{
      'novelId': novelId,
      'characters': characters
          .map(
            (c) => <String, dynamic>{
              'id': c.id,
              'name': c.name,
              'nickname': c.nickname,
              'role': c.role.name,
              'status': c.status,
              'gender': c.gender,
              'race': c.race,
              'ageText': c.ageText,
            },
          )
          .toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> getCharacter(String characterId) async {
    final repo = _ref.read(characterRepositoryProvider);
    final character = await repo.getCharacter(characterId);
    if (character == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Character not found: $characterId',
      );
    }
    return _characterDetail(character);
  }

  @override
  Future<Map<String, dynamic>> createCharacter(
    Map<String, dynamic> args,
  ) async {
    final novelId = _requireString(args, 'novelId');
    final name = _requireString(args, 'name');
    final repo = _ref.read(characterRepositoryProvider);
    final created = await repo.createCharacter(
      novelId: novelId,
      name: name,
      nickname: _optionalString(args, 'nickname'),
      role: CharacterRole.fromString(_optionalString(args, 'role')),
      ageText: _optionalString(args, 'ageText'),
      gender: _optionalString(args, 'gender'),
      race: _optionalString(args, 'race'),
      appearance: _optionalString(args, 'appearance'),
      goal: _optionalString(args, 'goal'),
      flaw: _optionalString(args, 'flaw'),
      fear: _optionalString(args, 'fear'),
      secret: _optionalString(args, 'secret'),
      backstory: _optionalString(args, 'backstory'),
      notes: _optionalString(args, 'notes'),
    );
    return _characterDetail(created);
  }

  @override
  Future<Map<String, dynamic>> updateCharacter(
    Map<String, dynamic> args,
  ) async {
    final characterId = _requireString(args, 'characterId');
    final repo = _ref.read(characterRepositoryProvider);
    final existing = await repo.getCharacter(characterId);
    if (existing == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Character not found: $characterId',
      );
    }

    final roleArg = _optionalString(args, 'role');
    final updated = existing.copyWith(
      name: _optionalString(args, 'name') ?? existing.name,
      nickname: _optionalString(args, 'nickname') ?? existing.nickname,
      role: roleArg != null ? CharacterRole.fromString(roleArg) : existing.role,
      ageText: _optionalString(args, 'ageText') ?? existing.ageText,
      gender: _optionalString(args, 'gender') ?? existing.gender,
      race: _optionalString(args, 'race') ?? existing.race,
      appearance: _optionalString(args, 'appearance') ?? existing.appearance,
      personality: _optionalString(args, 'personality') ?? existing.personality,
      motivation: _optionalString(args, 'motivation') ?? existing.motivation,
      goal: _optionalString(args, 'goal') ?? existing.goal,
      flaw: _optionalString(args, 'flaw') ?? existing.flaw,
      fear: _optionalString(args, 'fear') ?? existing.fear,
      secret: _optionalString(args, 'secret') ?? existing.secret,
      backstory: _optionalString(args, 'backstory') ?? existing.backstory,
      notes: _optionalString(args, 'notes') ?? existing.notes,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.updateCharacter(updated);
    return _characterDetail(updated);
  }

  @override
  Future<Map<String, dynamic>> listWorldEntries(String novelId) async {
    final repo = _ref.read(worldRepositoryProvider);
    final categories = await repo.watchCategories(novelId).first;
    final entries = await repo.watchEntries(novelId).first;
    return <String, dynamic>{
      'novelId': novelId,
      'categories': categories
          .map(
            (cat) => <String, dynamic>{
              'id': cat.id,
              'key': cat.key,
              'name': cat.name,
            },
          )
          .toList(),
      'entries': entries
          .map(
            (entry) => <String, dynamic>{
              'id': entry.id,
              'categoryId': entry.categoryId,
              'name': entry.name,
              'subtitle': entry.subtitle,
              'summary': entry.summary,
              'verifiedCanon': entry.verifiedCanon,
            },
          )
          .toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> createWorldEntry(
    Map<String, dynamic> args,
  ) async {
    final novelId = _requireString(args, 'novelId');
    final categoryId = _requireString(args, 'categoryId');
    final name = _requireString(args, 'name');
    final repo = _ref.read(worldRepositoryProvider);
    final created = await repo.createEntry(
      novelId: novelId,
      categoryId: categoryId,
      name: name,
      subtitle: _optionalString(args, 'subtitle'),
      summary: _optionalString(args, 'summary'),
      verifiedCanon: _optionalBool(args, 'verifiedCanon') ?? false,
    );
    return <String, dynamic>{
      'id': created.id,
      'novelId': created.novelId,
      'categoryId': created.categoryId,
      'name': created.name,
      'subtitle': created.subtitle,
      'summary': created.summary,
      'verifiedCanon': created.verifiedCanon,
    };
  }

  @override
  Future<Map<String, dynamic>> updateWorldEntry(
    Map<String, dynamic> args,
  ) async {
    final entryId = _requireString(args, 'entryId');
    final repo = _ref.read(worldRepositoryProvider);
    final existing = await repo.getEntry(entryId);
    if (existing == null) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'World entry not found: $entryId',
      );
    }

    final updated = existing.copyWith(
      name: _optionalString(args, 'name') ?? existing.name,
      subtitle: _optionalString(args, 'subtitle') ?? existing.subtitle,
      summary: _optionalString(args, 'summary') ?? existing.summary,
      verifiedCanon:
          _optionalBool(args, 'verifiedCanon') ?? existing.verifiedCanon,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.updateEntry(updated);
    return <String, dynamic>{
      'id': updated.id,
      'novelId': updated.novelId,
      'categoryId': updated.categoryId,
      'name': updated.name,
      'subtitle': updated.subtitle,
      'summary': updated.summary,
      'verifiedCanon': updated.verifiedCanon,
    };
  }

  @override
  Future<Map<String, dynamic>> listPlanning(String novelId) async {
    final repo = _ref.read(planningRepositoryProvider);
    final events = await repo.watchEvents(novelId).first;
    final scenes = await repo.watchScenes(novelId).first;
    return <String, dynamic>{
      'novelId': novelId,
      'timelineEvents': events
          .map(
            (e) => <String, dynamic>{
              'id': e.id,
              'title': e.title,
              'description': e.description,
              'dateText': e.dateText,
              'sortKey': e.sortKey,
              'notes': e.notes,
            },
          )
          .toList(),
      'sceneCards': scenes
          .map(
            (s) => <String, dynamic>{
              'id': s.id,
              'chapterId': s.chapterId,
              'title': s.title,
              'purpose': s.purpose,
              'dramaticQuestion': s.dramaticQuestion,
              'status': s.status,
              'position': s.position,
            },
          )
          .toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> createTimelineEvent(
    Map<String, dynamic> args,
  ) async {
    final novelId = _requireString(args, 'novelId');
    final title = _requireString(args, 'title');
    final repo = _ref.read(planningRepositoryProvider);
    final created = await repo.createEvent(
      novelId: novelId,
      title: title,
      description: _optionalString(args, 'description'),
      dateText: _optionalString(args, 'dateText'),
      sortKey: _optionalDouble(args, 'sortKey'),
      notes: _optionalString(args, 'notes'),
    );
    return <String, dynamic>{
      'id': created.id,
      'novelId': created.novelId,
      'title': created.title,
      'description': created.description,
      'dateText': created.dateText,
      'sortKey': created.sortKey,
    };
  }

  @override
  Future<Map<String, dynamic>> createSceneCard(
    Map<String, dynamic> args,
  ) async {
    final novelId = _requireString(args, 'novelId');
    final title = _requireString(args, 'title');
    final repo = _ref.read(planningRepositoryProvider);
    final created = await repo.createScene(
      novelId: novelId,
      chapterId: _optionalString(args, 'chapterId'),
      title: title,
      purpose: _optionalString(args, 'purpose'),
      dramaticQuestion: _optionalString(args, 'dramaticQuestion'),
    );
    return <String, dynamic>{
      'id': created.id,
      'novelId': created.novelId,
      'chapterId': created.chapterId,
      'title': created.title,
      'purpose': created.purpose,
      'dramaticQuestion': created.dramaticQuestion,
      'status': created.status,
    };
  }

  @override
  Future<Map<String, dynamic>> getAppSettings() async {
    return <String, dynamic>{
      'themeMode': _ref.read(themeModeProvider).name,
      'themeColor': _ref.read(themeColorProvider).id,
      'editorFontSize': _ref.read(editorFontSizeProvider),
      'editorFontFamily': _ref.read(editorFontFamilyProvider),
      'language': _ref.read(appLanguageProvider).code,
    };
  }

  @override
  Future<Map<String, dynamic>> updateAppSettings(
    Map<String, dynamic> args,
  ) async {
    final themeModeArg = _optionalString(args, 'themeMode');
    if (themeModeArg != null) {
      final mode = switch (themeModeArg) {
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => throw McpToolException(
            McpServerService.errInvalidParams,
            'Invalid themeMode "$themeModeArg". Expected system, light, or dark.',
          ),
      };
      await _ref.read(themeModeProvider.notifier).setThemeMode(mode);
    }

    final themeColorArg = _optionalString(args, 'themeColor');
    if (themeColorArg != null) {
      final matched = AppThemeColor.values.where((c) => c.id == themeColorArg);
      if (matched.isEmpty) {
        throw McpToolException(
          McpServerService.errInvalidParams,
          'Invalid themeColor "$themeColorArg".',
        );
      }
      await _ref.read(themeColorProvider.notifier).setThemeColor(matched.first);
    }

    final fontSizeArg = _optionalDouble(args, 'editorFontSize');
    if (fontSizeArg != null) {
      if (fontSizeArg < 12.0 || fontSizeArg > 28.0) {
        throw const McpToolException(
          McpServerService.errInvalidParams,
          'editorFontSize must be between 12 and 28.',
        );
      }
      await _ref.read(editorFontSizeProvider.notifier).setFontSize(fontSizeArg);
    }

    final fontFamilyArg = _optionalString(args, 'editorFontFamily');
    if (fontFamilyArg != null) {
      final matched = AppEditorTypography.availableFontFamilies.where(
        (f) => f.toLowerCase() == fontFamilyArg.toLowerCase(),
      );
      if (matched.isEmpty) {
        throw McpToolException(
          McpServerService.errInvalidParams,
          'Invalid editorFontFamily "$fontFamilyArg".',
        );
      }
      await _ref
          .read(editorFontFamilyProvider.notifier)
          .setFontFamily(matched.first);
    }

    final languageArg = _optionalString(args, 'language');
    if (languageArg != null) {
      final matched = AppLanguage.values.where((l) => l.code == languageArg);
      if (matched.isEmpty) {
        throw McpToolException(
          McpServerService.errInvalidParams,
          'Invalid language "$languageArg". Expected system, en, or id.',
        );
      }
      await _ref.read(appLanguageProvider.notifier).setLanguage(matched.first);
    }

    return getAppSettings();
  }

  @override
  Future<Map<String, dynamic>> deleteItem(String type, String id) async {
    switch (type) {
      case 'novel':
        await _ref.read(novelRepositoryProvider).deleteNovel(id);
        break;
      case 'chapter':
        await _ref.read(manuscriptRepositoryProvider).deleteChapter(id);
        break;
      case 'character':
        await _ref.read(characterRepositoryProvider).deleteCharacter(id);
        break;
      case 'world_entry':
        await _ref.read(worldRepositoryProvider).deleteEntry(id);
        break;
      case 'timeline_event':
        await _ref.read(planningRepositoryProvider).deleteEvent(id);
        break;
      case 'scene_card':
        await _ref.read(planningRepositoryProvider).deleteScene(id);
        break;
      default:
        throw McpToolException(
          McpServerService.errInvalidParams,
          'Unsupported delete type: $type',
        );
    }
    return <String, dynamic>{'deleted': true, 'type': type, 'id': id};
  }

  Map<String, dynamic> _novelSummary(NovelModel novel) {
    return <String, dynamic>{
      'id': novel.id,
      'title': novel.title,
      'genre': novel.genre,
      'status': novel.status.name,
      'totalWordCount': novel.totalWordCount,
      'chapterCount': novel.chapterCount,
      'updatedAt': novel.updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> _novelDetail(NovelModel novel) {
    return <String, dynamic>{
      'id': novel.id,
      'title': novel.title,
      'subtitle': novel.subtitle,
      'author': novel.author,
      'description': novel.description,
      'genre': novel.genre,
      'status': novel.status.name,
      'language': novel.language,
      'novelWordTarget': novel.novelWordTarget,
      'chapterWordTarget': novel.chapterWordTarget,
      'totalWordCount': novel.totalWordCount,
      'chapterCount': novel.chapterCount,
      'updatedAt': novel.updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> _characterDetail(CharacterModel c) {
    return <String, dynamic>{
      'id': c.id,
      'novelId': c.novelId,
      'name': c.name,
      'nickname': c.nickname,
      'role': c.role.name,
      'status': c.status,
      'ageText': c.ageText,
      'gender': c.gender,
      'race': c.race,
      'appearance': c.appearance,
      'personality': c.personality,
      'motivation': c.motivation,
      'goal': c.goal,
      'flaw': c.flaw,
      'fear': c.fear,
      'secret': c.secret,
      'backstory': c.backstory,
      'notes': c.notes,
    };
  }

  String _requireString(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value is! String || value.trim().isEmpty) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Parameter "$key" must be a non-empty string.',
      );
    }
    return value.trim();
  }

  String? _optionalString(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value == null) return null;
    if (value is! String) {
      throw McpToolException(
        McpServerService.errInvalidParams,
        'Parameter "$key" must be a string.',
      );
    }
    return value;
  }

  int? _optionalInt(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw McpToolException(
      McpServerService.errInvalidParams,
      'Parameter "$key" must be an integer.',
    );
  }

  double? _optionalDouble(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value == null) return null;
    if (value is num) return value.toDouble();
    throw McpToolException(
      McpServerService.errInvalidParams,
      'Parameter "$key" must be a number.',
    );
  }

  bool? _optionalBool(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value == null) return null;
    if (value is bool) return value;
    throw McpToolException(
      McpServerService.errInvalidParams,
      'Parameter "$key" must be a boolean.',
    );
  }
}

class McpServerNotifier extends StateNotifier<McpServerState> {
  static const String _prefsKey = 'novellie_mcp_config';

  final SharedPreferences? _prefs;
  late final McpServerService _service;

  McpServerNotifier({
    required McpToolHandler handler,
    SharedPreferences? prefs,
  }) : _prefs = prefs,
       super(
         McpServerState(
           status: McpServerStatus.stopped,
           config: _initialConfig(prefs),
         ),
       ) {
    _service = McpServerService(
      handler: handler,
      initialConfig: state.config,
      onRequest: _recordRequest,
    );
    if (_prefs == null) {
      unawaited(_loadAsync());
    } else if (_prefs.getString(_prefsKey) == null) {
      // Persist the generated token immediately so restarts keep the same client JSON.
      unawaited(_saveConfig(state.config));
    }
    unawaited(_refreshDisplayHost(state.config.allowLan));
  }

  static McpConfig _initialConfig(SharedPreferences? prefs) {
    if (prefs == null) {
      return McpConfig(authToken: McpConfig.generateToken());
    }
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return McpConfig(authToken: McpConfig.generateToken());
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return McpConfig.fromJson(decoded);
      }
    } catch (_) {}
    return McpConfig(authToken: McpConfig.generateToken());
  }

  Future<void> _loadAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (!mounted) return;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final loaded = McpConfig.fromJson(decoded);
          _service.updateConfig(loaded);
          state = state.copyWith(config: loaded);
          await _refreshDisplayHost(loaded.allowLan);
          return;
        }
      }
      await _saveConfig(state.config);
    } catch (e) {
      debugPrint('Failed to load MCP config: $e');
    }
  }

  Future<void> _saveConfig(McpConfig config) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(config.toJson()));
    } catch (e) {
      debugPrint('Failed to save MCP config: $e');
    }
  }

  Future<void> _refreshDisplayHost(bool allowLan) async {
    final host = await McpServerService.resolveDisplayHost(allowLan: allowLan);
    if (!mounted) return;
    state = state.copyWith(displayHost: host);
  }

  void _recordRequest(String method) {
    if (!mounted) return;
    state = state.copyWith(
      requestCount: state.requestCount + 1,
      lastMethod: method,
    );
  }

  Future<void> start() async {
    if (state.isStarting || state.isRunning) return;
    state = state.copyWith(
      status: McpServerStatus.starting,
      clearError: true,
    );
    try {
      final boundPort = await _service.start(state.config);
      final host = await McpServerService.resolveDisplayHost(
        allowLan: state.config.allowLan,
      );
      if (!mounted) return;
      state = state.copyWith(
        status: McpServerStatus.running,
        displayHost: host,
        activePort: boundPort,
        clearError: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: McpServerStatus.error,
        clearActivePort: true,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> stop() async {
    await _service.stop();
    if (!mounted) return;
    state = state.copyWith(
      status: McpServerStatus.stopped,
      clearActivePort: true,
      clearError: true,
    );
  }

  Future<void> toggleServer() async {
    if (state.isRunning) {
      await stop();
    } else {
      await start();
    }
  }

  Future<void> setAllowAll(bool allowAll) async {
    final updatedScopes = allowAll
        ? Set<McpPermissionScope>.unmodifiable(McpPermissionScope.values)
        : const <McpPermissionScope>{};
    await _updateConfig(state.config.copyWith(allowedScopes: updatedScopes));
  }

  Future<void> setScopeAllowed(McpPermissionScope scope, bool allowed) async {
    final next = Set<McpPermissionScope>.from(state.config.allowedScopes);
    if (allowed) {
      next.add(scope);
    } else {
      next.remove(scope);
    }
    await _updateConfig(
      state.config.copyWith(
        allowedScopes: Set<McpPermissionScope>.unmodifiable(next),
      ),
    );
  }

  Future<String?> setPort(int port) async {
    if (port < McpConfig.minPort || port > McpConfig.maxPort) {
      return 'Port must be between ${McpConfig.minPort} and ${McpConfig.maxPort}.';
    }
    final wasRunning = state.isRunning;
    await _updateConfig(state.config.copyWith(port: port));
    if (wasRunning) {
      await stop();
      await start();
    }
    return null;
  }

  Future<void> setAllowLan(bool allowLan) async {
    final wasRunning = state.isRunning;
    await _updateConfig(state.config.copyWith(allowLan: allowLan));
    await _refreshDisplayHost(allowLan);
    if (wasRunning) {
      await stop();
      await start();
    }
  }

  Future<void> regenerateToken() async {
    await _updateConfig(
      state.config.copyWith(authToken: McpConfig.generateToken()),
    );
  }

  Future<void> _updateConfig(McpConfig next) async {
    _service.updateConfig(next);
    state = state.copyWith(config: next);
    await _saveConfig(next);
  }

  @override
  void dispose() {
    unawaited(_service.stop());
    super.dispose();
  }
}

final mcpToolHandlerProvider = Provider<McpToolHandler>((ref) {
  return NovellieMcpToolHandler(ref);
});

final mcpServerProvider =
    StateNotifierProvider<McpServerNotifier, McpServerState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final handler = ref.watch(mcpToolHandlerProvider);
  return McpServerNotifier(handler: handler, prefs: prefs);
});
