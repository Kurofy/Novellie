import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utils/uuid_generator.dart';
import '../../characters/domain/models/character_model.dart';
import '../../manuscript/domain/models/manuscript_models.dart';
import '../../novels/domain/models/novel_model.dart';
import '../../outline/domain/models/planning_models.dart';
import '../../world/domain/models/world_models.dart';
import '../domain/project_filename_sanitizer.dart';
import '../domain/project_storage_models.dart';
import 'project_directory_store.dart';

class ProjectStorageService {
  static const int currentFormatVersion = 1;
  static const JsonEncoder _prettyJson = JsonEncoder.withIndent('  ');

  final AppDatabase _db;
  final ProjectDirectoryStore _store;
  final Future<Directory> Function()? _assetsDirResolver;

  ProjectStorageService(
    this._db,
    this._store, {
    Future<Directory> Function()? assetsDirResolver,
  }) : _assetsDirResolver = assetsDirResolver;

  ProjectDirectoryStore get store => _store;

  /// Writes a complete novel snapshot to `[rootUriOrPath]/[Sanitized_Novel_Title]/`.
  Future<ProjectSaveResult> saveNovelToFolder({
    required String novelId,
    required String rootUriOrPath,
    String? previousFolderName,
  }) async {
    if (!await _store.hasAccess(rootUriOrPath)) {
      throw const ProjectStorageException(
        ProjectStorageErrorCode.permissionDenied,
        'Cannot access the configured save directory. Re-select it in Settings.',
      );
    }

    final novelRow = await (_db.select(_db.novels)
          ..where((t) => t.id.equals(novelId) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (novelRow == null) {
      throw ProjectStorageException(
        ProjectStorageErrorCode.invalidProject,
        'Novel not found: $novelId',
      );
    }

    final novel = _novelFromRow(novelRow);
    final volumes = await (_db.select(_db.volumes)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    final arcs = await (_db.select(_db.arcs)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    final chapters = await (_db.select(_db.chapters)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.sequenceNumber),
            (t) => OrderingTerm.asc(t.position),
          ]))
        .get();
    final chapterIds = chapters.map((c) => c.id).toList();
    final contentsList = chapterIds.isEmpty
        ? <ChapterContent>[]
        : await (_db.select(_db.chapterContents)
              ..where((t) => t.chapterId.isIn(chapterIds)))
            .get();
    final contentsByChapterId = <String, ChapterContent>{
      for (final item in contentsList) item.chapterId: item,
    };

    final characters = await (_db.select(_db.characters)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    final relationships = await (_db.select(_db.characterRelationships)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull()))
        .get();
    final categories = await (_db.select(_db.worldCategories)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    final worldEntries = await (_db.select(_db.worldEntries)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    final events = await (_db.select(_db.events)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortKey)]))
        .get();
    final scenes = await (_db.select(_db.scenes)
          ..where((t) => t.novelId.equals(novelId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();

    final folderName = await _resolveTargetFolderName(
      rootUriOrPath: rootUriOrPath,
      novelId: novelId,
      novelTitle: novel.title,
      previousFolderName: previousFolderName,
    );

    await _store.ensureSubdirectory(rootUriOrPath, folderName);

    final keptAssets = <String>{};
    final coverAssetPath = await _exportAssetIfExists(
      rootUriOrPath: rootUriOrPath,
      folderName: folderName,
      sourcePath: novel.coverPath,
      assetPrefix: 'cover_${ProjectFilenameSanitizer.sanitizeFileSegment(novel.id)}',
      keptAssets: keptAssets,
    );

    final savedAt = DateTime.now().toUtc();
    final projectPayload = <String, dynamic>{
      'formatVersion': currentFormatVersion,
      'app': 'Novellie',
      'savedAt': savedAt.toIso8601String(),
      'novel': novel.toJson(coverAssetPath: coverAssetPath),
      'arcs': arcs.map((row) => _arcFromRow(row).toJson()).toList(),
      'worldCategories':
          categories.map((row) => _worldCategoryFromRow(row).toJson()).toList(),
      'characterRelationships':
          relationships.map((row) => _relationshipFromRow(row).toJson()).toList(),
      'timelineEvents':
          events.map((row) => _eventFromRow(row).toJson()).toList(),
      'sceneCards': scenes.map((row) => _sceneFromRow(row).toJson()).toList(),
    };
    await _store.writeStringFile(
      rootUriOrPath,
      <String>[folderName, 'project.json'],
      _prettyJson.convert(projectPayload),
    );

    // Volumes
    final keptVolumeFiles = <String>{};
    for (final row in volumes) {
      final fileName =
          'volume_${ProjectFilenameSanitizer.sanitizeFileSegment(row.id)}.json';
      keptVolumeFiles.add(fileName);
      await _store.writeStringFile(
        rootUriOrPath,
        <String>[folderName, 'volumes', fileName],
        _prettyJson.convert(_volumeFromRow(row).toJson()),
      );
    }
    await _pruneStaleFiles(
      rootUriOrPath,
      <String>[folderName, 'volumes'],
      keptVolumeFiles,
      prefix: 'volume_',
    );

    // Chapters (metadata + rich delta + plain text)
    final keptChapterFiles = <String>{};
    for (final row in chapters) {
      final fileName =
          'chapter_${ProjectFilenameSanitizer.sanitizeFileSegment(row.id)}.json';
      keptChapterFiles.add(fileName);
      final contentRow = contentsByChapterId[row.id];
      final rawDelta = contentRow?.deltaJson ?? ChapterContentModel.defaultDelta;
      final exportedDelta = await _exportChapterDeltaAssets(
        rootUriOrPath: rootUriOrPath,
        folderName: folderName,
        chapterId: row.id,
        deltaJson: rawDelta,
        keptAssets: keptAssets,
      );
      final chapterPayload = <String, dynamic>{
        ..._chapterFromRow(row).toJson(),
        'deltaJson': exportedDelta,
        'plainText': contentRow?.plainText ?? '',
        'charCount': contentRow?.charCount ?? 0,
        'formatVersion': contentRow?.formatVersion ?? 1,
      };
      await _store.writeStringFile(
        rootUriOrPath,
        <String>[folderName, 'chapters', fileName],
        _prettyJson.convert(chapterPayload),
      );
    }
    await _pruneStaleFiles(
      rootUriOrPath,
      <String>[folderName, 'chapters'],
      keptChapterFiles,
      prefix: 'chapter_',
    );

    // Characters
    final keptCharFiles = <String>{};
    for (final row in characters) {
      final fileName =
          'char_${ProjectFilenameSanitizer.sanitizeFileSegment(row.id)}.json';
      keptCharFiles.add(fileName);
      final model = _characterFromRow(row);
      final portraitAsset = await _exportAssetIfExists(
        rootUriOrPath: rootUriOrPath,
        folderName: folderName,
        sourcePath: model.portraitPath,
        assetPrefix: 'char_${ProjectFilenameSanitizer.sanitizeFileSegment(model.id)}',
        keptAssets: keptAssets,
      );
      await _store.writeStringFile(
        rootUriOrPath,
        <String>[folderName, 'characters', fileName],
        _prettyJson.convert(model.toJson(portraitAssetPath: portraitAsset)),
      );
    }
    await _pruneStaleFiles(
      rootUriOrPath,
      <String>[folderName, 'characters'],
      keptCharFiles,
      prefix: 'char_',
    );

    // World entries
    final keptWorldFiles = <String>{};
    for (final row in worldEntries) {
      final fileName =
          'world_${ProjectFilenameSanitizer.sanitizeFileSegment(row.id)}.json';
      keptWorldFiles.add(fileName);
      final model = _worldEntryFromRow(row);
      final worldCoverAsset = await _exportAssetIfExists(
        rootUriOrPath: rootUriOrPath,
        folderName: folderName,
        sourcePath: model.coverPath,
        assetPrefix:
            'world_${ProjectFilenameSanitizer.sanitizeFileSegment(model.id)}',
        keptAssets: keptAssets,
      );
      final sections = await (_db.select(_db.worldEntrySections)
            ..where((t) => t.entryId.equals(row.id))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();
      final payload = <String, dynamic>{
        ...model.toJson(coverAssetPath: worldCoverAsset),
        'attributesJson': row.attributesJson,
        'sections': sections
            .map(
              (s) => <String, dynamic>{
                'id': s.id,
                'kind': s.kind,
                'heading': s.heading,
                'body': s.body,
                'position': s.position,
                'createdAt': s.createdAt,
                'updatedAt': s.updatedAt,
              },
            )
            .toList(),
      };
      await _store.writeStringFile(
        rootUriOrPath,
        <String>[folderName, 'world', fileName],
        _prettyJson.convert(payload),
      );
    }
    await _pruneStaleFiles(
      rootUriOrPath,
      <String>[folderName, 'world'],
      keptWorldFiles,
      prefix: 'world_',
    );

    return ProjectSaveResult(
      novelId: novelId,
      folderName: folderName,
      locationLabel:
          '${LocalFsDirectoryStore.formatDisplayLabel(rootUriOrPath)}/$folderName',
      savedAt: savedAt,
      chapterCount: chapters.length,
      characterCount: characters.length,
      worldEntryCount: worldEntries.length,
    );
  }

  /// Validates a user-picked project folder and detects existing novel conflicts.
  Future<ProjectImportPreview> inspectProjectFolder(
    PickedDirectory directory,
  ) async {
    final projectRaw = await _store.readStringFile(
      directory.uriOrPath,
      const <String>['project.json'],
    );
    if (projectRaw == null || projectRaw.trim().isEmpty) {
      throw const ProjectStorageException(
        ProjectStorageErrorCode.invalidProject,
        'Selected folder is not a valid Novellie project (missing project.json).',
      );
    }

    final projectJson = _decodeJsonMap(projectRaw, 'project.json');
    final novelMap = _extractNovelMap(projectJson);
    final novel = NovelModel.fromJson(novelMap);
    if (novel.id.isEmpty) {
      throw const ProjectStorageException(
        ProjectStorageErrorCode.invalidProject,
        'project.json is missing a valid novel ID.',
      );
    }

    final volumeFiles = await _store.listFileNames(
      directory.uriOrPath,
      const <String>['volumes'],
    );
    final chapterFiles = await _store.listFileNames(
      directory.uriOrPath,
      const <String>['chapters'],
    );
    final charFiles = await _store.listFileNames(
      directory.uriOrPath,
      const <String>['characters'],
    );
    final worldFiles = await _store.listFileNames(
      directory.uriOrPath,
      const <String>['world'],
    );

    final existingById = await (_db.select(_db.novels)
          ..where((t) => t.id.equals(novel.id) & t.deletedAt.isNull()))
        .getSingleOrNull();

    Novel? existingByTitle;
    if (existingById == null) {
      final allActive = await (_db.select(_db.novels)
            ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
          .get();
      final lowerTitle = novel.title.trim().toLowerCase();
      for (final row in allActive) {
        if (row.title.trim().toLowerCase() == lowerTitle) {
          existingByTitle = row;
          break;
        }
      }
    }

    return ProjectImportPreview(
      directory: directory,
      novelId: novel.id,
      title: novel.title,
      genre: novel.genre,
      volumeCount: volumeFiles.where((f) => f.endsWith('.json')).length,
      chapterCount: chapterFiles.where((f) => f.endsWith('.json')).length,
      characterCount: charFiles.where((f) => f.endsWith('.json')).length,
      worldEntryCount: worldFiles.where((f) => f.endsWith('.json')).length,
      formatVersion: (projectJson['formatVersion'] as num?)?.toInt() ?? 1,
      existingNovelIdById: existingById?.id,
      existingNovelIdByTitle: existingByTitle?.id,
      existingNovelTitle: existingById?.title ?? existingByTitle?.title,
    );
  }

  /// Imports a validated project folder into Drift and restores copied assets.
  Future<ProjectImportResult> importProjectFolder({
    required ProjectImportPreview preview,
    ProjectConflictResolution resolution = ProjectConflictResolution.keepBoth,
  }) async {
    final folderUri = preview.directory.uriOrPath;
    final projectRaw = await _store.readStringFile(
      folderUri,
      const <String>['project.json'],
    );
    if (projectRaw == null) {
      throw const ProjectStorageException(
        ProjectStorageErrorCode.folderNotFound,
        'project.json is no longer accessible in the selected folder.',
      );
    }

    final projectJson = _decodeJsonMap(projectRaw, 'project.json');
    final sourceNovel = NovelModel.fromJson(_extractNovelMap(projectJson));
    final keepBoth =
        preview.hasConflict && resolution == ProjectConflictResolution.keepBoth;
    final overwriteTargetId = resolution == ProjectConflictResolution.overwrite
        ? preview.conflictingNovelId
        : null;

    final targetNovelId = keepBoth
        ? generateUuid()
        : (overwriteTargetId ?? sourceNovel.id);

    final targetTitle =
        keepBoth && preview.existingNovelIdByTitle != null
            ? '${sourceNovel.title} (Imported)'
            : sourceNovel.title;

    // Parse all entity JSON files before mutating Drift so corrupted files abort cleanly.
    final volumeModels = <VolumeModel>[];
    for (final file in await _store.listFileNames(folderUri, const <String>['volumes'])) {
      if (!file.endsWith('.json')) continue;
      final raw = await _store.readStringFile(folderUri, <String>['volumes', file]);
      if (raw == null) continue;
      volumeModels.add(VolumeModel.fromJson(_decodeJsonMap(raw, file)));
    }
    volumeModels.sort((a, b) => a.position.compareTo(b.position));

    final arcModels = <ArcModel>[];
    final rawArcs = projectJson['arcs'];
    if (rawArcs is List<dynamic>) {
      for (final item in rawArcs) {
        if (item is Map<String, dynamic>) {
          arcModels.add(ArcModel.fromJson(item));
        }
      }
    }

    final chapterPairs = <(ChapterModel, ChapterContentModel)>[];
    for (final file in await _store.listFileNames(folderUri, const <String>['chapters'])) {
      if (!file.endsWith('.json')) continue;
      final raw = await _store.readStringFile(folderUri, <String>['chapters', file]);
      if (raw == null) continue;
      final map = _decodeJsonMap(raw, file);
      final chapter = ChapterModel.fromJson(map);
      final content = ChapterContentModel.fromJson(map);
      chapterPairs.add((chapter, content));
    }
    chapterPairs.sort((a, b) {
      final seq = a.$1.sequenceNumber.compareTo(b.$1.sequenceNumber);
      return seq != 0 ? seq : a.$1.position.compareTo(b.$1.position);
    });

    final characterModels = <CharacterModel>[];
    for (final file in await _store.listFileNames(folderUri, const <String>['characters'])) {
      if (!file.endsWith('.json')) continue;
      final raw = await _store.readStringFile(folderUri, <String>['characters', file]);
      if (raw == null) continue;
      characterModels.add(CharacterModel.fromJson(_decodeJsonMap(raw, file)));
    }

    final relationshipModels = <CharacterRelationshipModel>[];
    final rawRels = projectJson['characterRelationships'];
    if (rawRels is List<dynamic>) {
      for (final item in rawRels) {
        if (item is Map<String, dynamic>) {
          relationshipModels.add(CharacterRelationshipModel.fromJson(item));
        }
      }
    }

    final categoryModels = <WorldCategoryModel>[];
    final rawCats = projectJson['worldCategories'];
    if (rawCats is List<dynamic>) {
      for (final item in rawCats) {
        if (item is Map<String, dynamic>) {
          categoryModels.add(WorldCategoryModel.fromJson(item));
        }
      }
    }

    final worldEntriesRaw = <(WorldEntryModel, String, List<Map<String, dynamic>>)>[];
    for (final file in await _store.listFileNames(folderUri, const <String>['world'])) {
      if (!file.endsWith('.json')) continue;
      final raw = await _store.readStringFile(folderUri, <String>['world', file]);
      if (raw == null) continue;
      final map = _decodeJsonMap(raw, file);
      final entry = WorldEntryModel.fromJson(map);
      final attrs = (map['attributesJson'] as String?) ?? '{}';
      final sections = <Map<String, dynamic>>[];
      final rawSections = map['sections'];
      if (rawSections is List<dynamic>) {
        for (final s in rawSections) {
          if (s is Map<String, dynamic>) {
            sections.add(s);
          }
        }
      }
      worldEntriesRaw.add((entry, attrs, sections));
    }

    final eventModels = <TimelineEventModel>[];
    final rawEvents = projectJson['timelineEvents'];
    if (rawEvents is List<dynamic>) {
      for (final item in rawEvents) {
        if (item is Map<String, dynamic>) {
          eventModels.add(TimelineEventModel.fromJson(item));
        }
      }
    }

    final sceneModels = <SceneCardModel>[];
    final rawScenes = projectJson['sceneCards'];
    if (rawScenes is List<dynamic>) {
      for (final item in rawScenes) {
        if (item is Map<String, dynamic>) {
          sceneModels.add(SceneCardModel.fromJson(item));
        }
      }
    }

    // Build ID maps (identity for normal/overwrite, fresh UUIDs for keepBoth).
    String mapId(Map<String, String> table, String oldId) {
      if (oldId.isEmpty) {
        return generateUuid();
      }
      if (!keepBoth) return oldId;
      return table.putIfAbsent(oldId, generateUuid);
    }

    final volumeIdMap = <String, String>{};
    final arcIdMap = <String, String>{};
    final chapterIdMap = <String, String>{};
    final charIdMap = <String, String>{};
    final catIdMap = <String, String>{};
    final worldIdMap = <String, String>{};

    // Ensure at least one volume & arc exist if chapters are present without them.
    if (volumeModels.isEmpty && chapterPairs.isNotEmpty) {
      volumeModels.add(
        VolumeModel(
          id: generateUuid(),
          novelId: targetNovelId,
          title: 'Volume 1',
          position: 0,
        ),
      );
    }
    for (final v in volumeModels) {
      mapId(volumeIdMap, v.id);
    }

    if (arcModels.isEmpty && volumeModels.isNotEmpty) {
      arcModels.add(
        ArcModel(
          id: generateUuid(),
          novelId: targetNovelId,
          volumeId: volumeModels.first.id,
          title: 'Arc 1',
          position: 0,
        ),
      );
    }
    for (final a in arcModels) {
      mapId(arcIdMap, a.id);
    }

    if (categoryModels.isEmpty && worldEntriesRaw.isNotEmpty) {
      categoryModels.add(
        WorldCategoryModel(
          id: generateUuid(),
          novelId: targetNovelId,
          key: 'concepts',
          name: 'Concepts & Lore',
          icon: 'lightbulb',
          position: 0,
          isBuiltin: true,
        ),
      );
    }
    for (final cat in categoryModels) {
      mapId(catIdMap, cat.id);
    }

    // Restore referenced assets from the project folder's assets/ directory.
    final importedCoverPath = await _importAssetIfRelative(
      folderUri: folderUri,
      novelId: targetNovelId,
      assetRef: sourceNovel.coverPath,
    );

    final importedCharPortraits = <String, String?>{};
    for (final c in characterModels) {
      importedCharPortraits[c.id] = await _importAssetIfRelative(
        folderUri: folderUri,
        novelId: targetNovelId,
        assetRef: c.portraitPath,
      );
    }

    final importedWorldCovers = <String, String?>{};
    for (final entryTuple in worldEntriesRaw) {
      importedWorldCovers[entryTuple.$1.id] = await _importAssetIfRelative(
        folderUri: folderUri,
        novelId: targetNovelId,
        assetRef: entryTuple.$1.coverPath,
      );
    }

    final importedChapterDeltas = <String, String>{};
    for (final pair in chapterPairs) {
      importedChapterDeltas[pair.$1.id] = await _importChapterDeltaAssets(
        folderUri: folderUri,
        novelId: targetNovelId,
        deltaJson: pair.$2.deltaJson,
      );
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final totalWords = chapterPairs.fold<int>(
      0,
      (sum, pair) => sum + pair.$2.wordCount,
    );

    await _db.transaction(() async {
      if (overwriteTargetId != null) {
        await _purgeNovelRecords(overwriteTargetId);
      }

      await _db.into(_db.novels).insertOnConflictUpdate(
            NovelsCompanion(
              id: Value(targetNovelId),
              title: Value(targetTitle),
              subtitle: Value(sourceNovel.subtitle),
              author: Value(sourceNovel.author),
              coverPath: Value(importedCoverPath),
              description: Value(sourceNovel.description),
              genre: Value(sourceNovel.genre),
              status: Value(sourceNovel.status.name),
              language: Value(sourceNovel.language),
              pov: Value(sourceNovel.pov),
              tense: Value(sourceNovel.tense),
              dialogueStyle: Value(sourceNovel.dialogueStyle),
              quotationStyle: Value(sourceNovel.quotationStyle),
              chapterWordTarget: Value(sourceNovel.chapterWordTarget),
              novelWordTarget: Value(sourceNovel.novelWordTarget),
              aiContextAllowed: Value(sourceNovel.aiContextAllowed),
              totalWordCount: Value(totalWords),
              chapterCount: Value(chapterPairs.length),
              lastOpenedAt: Value(nowMs),
              createdAt: Value(sourceNovel.createdAt.millisecondsSinceEpoch),
              updatedAt: Value(nowMs),
              archivedAt: const Value(null),
              deletedAt: const Value(null),
            ),
          );

      for (final v in volumeModels) {
        final newVolId = mapId(volumeIdMap, v.id);
        await _db.into(_db.volumes).insertOnConflictUpdate(
              VolumesCompanion(
                id: Value(newVolId),
                novelId: Value(targetNovelId),
                title: Value(v.title),
                description: Value(v.description),
                position: Value(v.position),
                collapsed: Value(v.collapsed),
                createdAt: Value(nowMs),
                updatedAt: Value(nowMs),
                deletedAt: const Value(null),
              ),
            );
      }

      final fallbackVolumeId =
          volumeModels.isNotEmpty ? mapId(volumeIdMap, volumeModels.first.id) : null;
      for (final a in arcModels) {
        final newArcId = mapId(arcIdMap, a.id);
        final mappedVolId = volumeIdMap[a.volumeId] ?? fallbackVolumeId;
        if (mappedVolId == null) continue;
        await _db.into(_db.arcs).insertOnConflictUpdate(
              ArcsCompanion(
                id: Value(newArcId),
                novelId: Value(targetNovelId),
                volumeId: Value(mappedVolId),
                title: Value(a.title),
                description: Value(a.description),
                position: Value(a.position),
                collapsed: Value(a.collapsed),
                createdAt: Value(nowMs),
                updatedAt: Value(nowMs),
                deletedAt: const Value(null),
              ),
            );
      }

      final fallbackArcId =
          arcModels.isNotEmpty ? mapId(arcIdMap, arcModels.first.id) : null;
      for (final pair in chapterPairs) {
        final ch = pair.$1;
        final content = pair.$2;
        final newChapterId = mapId(chapterIdMap, ch.id);
        final mappedArcId = arcIdMap[ch.arcId] ?? fallbackArcId;
        if (mappedArcId == null) continue;

        await _db.into(_db.chapters).insertOnConflictUpdate(
              ChaptersCompanion(
                id: Value(newChapterId),
                novelId: Value(targetNovelId),
                arcId: Value(mappedArcId),
                title: Value(ch.title),
                position: Value(ch.position),
                sequenceNumber: Value(ch.sequenceNumber),
                status: Value(ch.status.name),
                summary: Value(ch.summary),
                authorNote: Value(ch.authorNote),
                wordCount: Value(content.wordCount),
                createdAt: Value(ch.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(ch.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );

        await _db.into(_db.chapterContents).insertOnConflictUpdate(
              ChapterContentsCompanion(
                chapterId: Value(newChapterId),
                deltaJson: Value(
                  importedChapterDeltas[ch.id] ?? content.deltaJson,
                ),
                plainText: Value(content.plainText),
                wordCount: Value(content.wordCount),
                charCount: Value(content.charCount),
                formatVersion: Value(content.formatVersion),
                updatedAt: Value(content.updatedAt.millisecondsSinceEpoch),
              ),
            );
      }

      for (final c in characterModels) {
        final newCharId = mapId(charIdMap, c.id);
        await _db.into(_db.characters).insertOnConflictUpdate(
              CharactersCompanion(
                id: Value(newCharId),
                novelId: Value(targetNovelId),
                name: Value(c.name),
                nickname: Value(c.nickname),
                ageText: Value(c.ageText),
                gender: Value(c.gender),
                pronouns: Value(c.pronouns),
                role: Value(c.role.name),
                moralAlignment: Value(c.moralAlignment),
                status: Value(c.status),
                appearance: Value(c.appearance),
                personality: Value(c.personality),
                motivation: Value(c.motivation),
                goal: Value(c.goal),
                fear: Value(c.fear),
                secret: Value(c.secret),
                flaw: Value(c.flaw),
                strengths: Value(c.strengths),
                weaknesses: Value(c.weaknesses),
                backstory: Value(c.backstory),
                arcType: Value(c.arcType),
                arcSummary: Value(c.arcSummary),
                portraitPath: Value(importedCharPortraits[c.id]),
                notes: Value(c.notes),
                createdAt: Value(c.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(c.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );
      }

      for (final rel in relationshipModels) {
        final aId = charIdMap[rel.characterAId];
        final bId = charIdMap[rel.characterBId];
        if (aId == null || bId == null) continue;
        await _db.into(_db.characterRelationships).insertOnConflictUpdate(
              CharacterRelationshipsCompanion(
                id: Value(keepBoth ? generateUuid() : rel.id),
                novelId: Value(targetNovelId),
                characterAId: Value(aId),
                characterBId: Value(bId),
                type: Value(rel.type),
                customLabel: Value(rel.customLabel),
                description: Value(rel.description),
                createdAt: Value(rel.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(rel.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );
      }

      for (final cat in categoryModels) {
        final newCatId = mapId(catIdMap, cat.id);
        await _db.into(_db.worldCategories).insertOnConflictUpdate(
              WorldCategoriesCompanion(
                id: Value(newCatId),
                novelId: Value(targetNovelId),
                key: Value(cat.key),
                name: Value(cat.name),
                icon: Value(cat.icon),
                position: Value(cat.position),
                isBuiltin: Value(cat.isBuiltin),
                createdAt: Value(nowMs),
                updatedAt: Value(nowMs),
                deletedAt: const Value(null),
              ),
            );
      }

      final fallbackCatId =
          categoryModels.isNotEmpty ? mapId(catIdMap, categoryModels.first.id) : null;
      for (final tuple in worldEntriesRaw) {
        final entry = tuple.$1;
        final attrs = tuple.$2;
        final sections = tuple.$3;
        final newEntryId = mapId(worldIdMap, entry.id);
        final mappedCatId = catIdMap[entry.categoryId] ?? fallbackCatId;
        if (mappedCatId == null) continue;

        await _db.into(_db.worldEntries).insertOnConflictUpdate(
              WorldEntriesCompanion(
                id: Value(newEntryId),
                novelId: Value(targetNovelId),
                categoryId: Value(mappedCatId),
                parentId: Value(
                  entry.parentId != null ? worldIdMap[entry.parentId] : null,
                ),
                name: Value(entry.name),
                subtitle: Value(entry.subtitle),
                summary: Value(entry.summary),
                coverPath: Value(importedWorldCovers[entry.id]),
                attributesJson: Value(attrs),
                verifiedCanon: Value(entry.verifiedCanon),
                createdAt: Value(entry.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(entry.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );

        for (final s in sections) {
          final sectionId = keepBoth
              ? generateUuid()
              : ((s['id'] as String?) ?? generateUuid());
          await _db.into(_db.worldEntrySections).insertOnConflictUpdate(
                WorldEntrySectionsCompanion(
                  id: Value(sectionId),
                  entryId: Value(newEntryId),
                  kind: Value((s['kind'] as String?) ?? 'text'),
                  heading: Value((s['heading'] as String?) ?? ''),
                  body: Value(s['body'] as String?),
                  position: Value((s['position'] as num?)?.toInt() ?? 0),
                  createdAt: Value((s['createdAt'] as num?)?.toInt() ?? nowMs),
                  updatedAt: Value((s['updatedAt'] as num?)?.toInt() ?? nowMs),
                ),
              );
        }
      }

      for (final e in eventModels) {
        await _db.into(_db.events).insertOnConflictUpdate(
              EventsCompanion(
                id: Value(keepBoth ? generateUuid() : e.id),
                novelId: Value(targetNovelId),
                title: Value(e.title),
                description: Value(e.description),
                dateText: Value(e.dateText),
                sortKey: Value(e.sortKey),
                notes: Value(e.notes),
                color: Value(e.color),
                createdAt: Value(e.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(e.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );
      }

      for (final s in sceneModels) {
        await _db.into(_db.scenes).insertOnConflictUpdate(
              ScenesCompanion(
                id: Value(keepBoth ? generateUuid() : s.id),
                novelId: Value(targetNovelId),
                arcId: Value(s.arcId != null ? arcIdMap[s.arcId] : null),
                chapterId: Value(
                  s.chapterId != null ? chapterIdMap[s.chapterId] : null,
                ),
                title: Value(s.title),
                purpose: Value(s.purpose),
                status: Value(s.status),
                dramaticQuestion: Value(s.dramaticQuestion),
                openingValue: Value(s.openingValue),
                closingValue: Value(s.closingValue),
                desiredOutcome: Value(s.desiredOutcome),
                notes: Value(s.notes),
                position: Value(s.position),
                createdAt: Value(s.createdAt.millisecondsSinceEpoch),
                updatedAt: Value(s.updatedAt.millisecondsSinceEpoch),
                deletedAt: const Value(null),
              ),
            );
      }
    });

    _db.notifyUpdates(<TableUpdate>{
      TableUpdate.onTable(_db.novels),
      TableUpdate.onTable(_db.volumes),
      TableUpdate.onTable(_db.arcs),
      TableUpdate.onTable(_db.chapters),
      TableUpdate.onTable(_db.chapterContents),
      TableUpdate.onTable(_db.characters),
      TableUpdate.onTable(_db.characterRelationships),
      TableUpdate.onTable(_db.worldCategories),
      TableUpdate.onTable(_db.worldEntries),
      TableUpdate.onTable(_db.worldEntrySections),
      TableUpdate.onTable(_db.events),
      TableUpdate.onTable(_db.scenes),
    });

    return ProjectImportResult(
      novelId: targetNovelId,
      title: targetTitle,
      chapterCount: chapterPairs.length,
      characterCount: characterModels.length,
      worldEntryCount: worldEntriesRaw.length,
      wasOverwritten: overwriteTargetId != null,
    );
  }

  Future<void> _purgeNovelRecords(String novelId) async {
    final existingChapters = await (_db.select(_db.chapters)
          ..where((t) => t.novelId.equals(novelId)))
        .get();
    final chapterIds = existingChapters.map((c) => c.id).toList();
    if (chapterIds.isNotEmpty) {
      await (_db.delete(_db.chapterContents)
            ..where((t) => t.chapterId.isIn(chapterIds)))
          .go();
      await (_db.delete(_db.chapterVersions)
            ..where((t) => t.chapterId.isIn(chapterIds)))
          .go();
    }

    final existingScenes = await (_db.select(_db.scenes)
          ..where((t) => t.novelId.equals(novelId)))
        .get();
    final sceneIds = existingScenes.map((s) => s.id).toList();
    if (sceneIds.isNotEmpty) {
      await (_db.delete(_db.sceneCharacters)
            ..where((t) => t.sceneId.isIn(sceneIds)))
          .go();
      await (_db.delete(_db.sceneBeats)..where((t) => t.sceneId.isIn(sceneIds)))
          .go();
    }

    final existingEntries = await (_db.select(_db.worldEntries)
          ..where((t) => t.novelId.equals(novelId)))
        .get();
    final entryIds = existingEntries.map((e) => e.id).toList();
    if (entryIds.isNotEmpty) {
      await (_db.delete(_db.worldEntrySections)
            ..where((t) => t.entryId.isIn(entryIds)))
          .go();
    }

    final existingChars = await (_db.select(_db.characters)
          ..where((t) => t.novelId.equals(novelId)))
        .get();
    final charIds = existingChars.map((c) => c.id).toList();
    if (charIds.isNotEmpty) {
      await (_db.delete(_db.characterAliases)
            ..where((t) => t.characterId.isIn(charIds)))
          .go();
    }

    await (_db.delete(_db.entityMentions)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.entityLinks)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.scenes)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.events)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.timelinePeriods)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.characterRelationships)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.characters)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.worldEntries)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.worldCategories)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.chapters)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.arcs)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.volumes)..where((t) => t.novelId.equals(novelId))).go();
    await (_db.delete(_db.novels)..where((t) => t.id.equals(novelId))).go();
  }

  Future<String> _resolveTargetFolderName({
    required String rootUriOrPath,
    required String novelId,
    required String novelTitle,
    String? previousFolderName,
  }) async {
    final desired = ProjectFilenameSanitizer.sanitizeFolderName(
      novelTitle,
      fallbackId: novelId,
    );

    if (previousFolderName != null &&
        previousFolderName.isNotEmpty &&
        previousFolderName != desired) {
      final oldExists =
          await _store.subdirectoryExists(rootUriOrPath, previousFolderName);
      if (oldExists) {
        final desiredExists =
            await _store.subdirectoryExists(rootUriOrPath, desired);
        if (!desiredExists) {
          final renamed = await _store.renameSubdirectory(
            rootUriOrPath,
            previousFolderName,
            desired,
          );
          if (renamed) return desired;
        } else if (await _folderBelongsToNovel(rootUriOrPath, desired, novelId)) {
          return desired;
        }
        // Keep previous folder if rename collides with a different novel.
        return previousFolderName;
      }
    }

    if (await _store.subdirectoryExists(rootUriOrPath, desired)) {
      if (await _folderBelongsToNovel(rootUriOrPath, desired, novelId)) {
        return desired;
      }
      return ProjectFilenameSanitizer.disambiguateFolderName(desired, novelId);
    }

    return desired;
  }

  Future<bool> _folderBelongsToNovel(
    String rootUriOrPath,
    String folderName,
    String novelId,
  ) async {
    try {
      final raw = await _store.readStringFile(
        rootUriOrPath,
        <String>[folderName, 'project.json'],
      );
      if (raw == null || raw.trim().isEmpty) return true;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final novelMap = decoded['novel'];
      if (novelMap is Map<String, dynamic>) {
        return novelMap['id'] == novelId;
      }
      return decoded['id'] == novelId;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _exportAssetIfExists({
    required String rootUriOrPath,
    required String folderName,
    required String? sourcePath,
    required String assetPrefix,
    required Set<String> keptAssets,
  }) async {
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) return null;
      final ext = p.extension(sourcePath).isNotEmpty
          ? p.extension(sourcePath).toLowerCase()
          : '.bin';
      final assetFileName = '$assetPrefix$ext';
      final bytes = await sourceFile.readAsBytes();
      await _store.writeBytesFile(
        rootUriOrPath,
        <String>[folderName, 'assets', assetFileName],
        bytes,
        mimeType: _mimeTypeForExt(ext),
      );
      keptAssets.add(assetFileName);
      return 'assets/$assetFileName';
    } catch (_) {
      return null;
    }
  }

  Future<String> _exportChapterDeltaAssets({
    required String rootUriOrPath,
    required String folderName,
    required String chapterId,
    required String deltaJson,
    required Set<String> keptAssets,
  }) async {
    try {
      final decoded = jsonDecode(deltaJson);
      if (decoded is! Map<String, dynamic>) return deltaJson;
      final rawImages = decoded['images'];
      if (rawImages is! List<dynamic> || rawImages.isEmpty) return deltaJson;

      final updatedImages = <dynamic>[];
      var index = 0;
      for (final item in rawImages) {
        if (item is Map<String, dynamic>) {
          final rawPath = item['path'] as String?;
          final exported = await _exportAssetIfExists(
            rootUriOrPath: rootUriOrPath,
            folderName: folderName,
            sourcePath: rawPath,
            assetPrefix:
                'img_${ProjectFilenameSanitizer.sanitizeFileSegment(chapterId)}_$index',
            keptAssets: keptAssets,
          );
          updatedImages.add(<String, dynamic>{
            ...item,
            if (exported != null) 'path': exported,
          });
          index++;
        } else {
          updatedImages.add(item);
        }
      }
      return jsonEncode(<String, dynamic>{
        ...decoded,
        'images': updatedImages,
      });
    } catch (_) {
      return deltaJson;
    }
  }

  Future<String?> _importAssetIfRelative({
    required String folderUri,
    required String novelId,
    required String? assetRef,
  }) async {
    if (assetRef == null || assetRef.trim().isEmpty) return null;
    if (!assetRef.startsWith('assets/')) {
      return await File(assetRef).exists() ? assetRef : null;
    }
    final fileName = assetRef.substring('assets/'.length);
    if (fileName.isEmpty || fileName.contains('..')) return null;

    final bytes = await _store.readBytesFile(
      folderUri,
      <String>['assets', fileName],
    );
    if (bytes == null || bytes.isEmpty) return null;

    final baseDir = _assetsDirResolver != null
        ? await _assetsDirResolver()
        : await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(baseDir.path, 'project_assets', novelId));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final outFile = File(p.join(targetDir.path, fileName));
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile.path;
  }

  Future<String> _importChapterDeltaAssets({
    required String folderUri,
    required String novelId,
    required String deltaJson,
  }) async {
    try {
      final decoded = jsonDecode(deltaJson);
      if (decoded is! Map<String, dynamic>) return deltaJson;
      final rawImages = decoded['images'];
      if (rawImages is! List<dynamic> || rawImages.isEmpty) return deltaJson;

      final updatedImages = <dynamic>[];
      for (final item in rawImages) {
        if (item is Map<String, dynamic>) {
          final rawPath = item['path'] as String?;
          final restored = await _importAssetIfRelative(
            folderUri: folderUri,
            novelId: novelId,
            assetRef: rawPath,
          );
          updatedImages.add(<String, dynamic>{
            ...item,
            if (restored != null) 'path': restored,
          });
        } else {
          updatedImages.add(item);
        }
      }
      return jsonEncode(<String, dynamic>{
        ...decoded,
        'images': updatedImages,
      });
    } catch (_) {
      return deltaJson;
    }
  }

  Future<void> _pruneStaleFiles(
    String rootUriOrPath,
    List<String> dirSegments,
    Set<String> keepFileNames, {
    required String prefix,
  }) async {
    try {
      final existing = await _store.listFileNames(rootUriOrPath, dirSegments);
      for (final name in existing) {
        if (name.startsWith(prefix) &&
            name.endsWith('.json') &&
            !keepFileNames.contains(name)) {
          await _store.deleteFile(rootUriOrPath, <String>[...dirSegments, name]);
        }
      }
    } catch (_) {}
  }

  Map<String, dynamic> _decodeJsonMap(String raw, String fileName) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw ProjectStorageException(
          ProjectStorageErrorCode.corruptedJson,
          'Corrupted JSON in $fileName (expected a JSON object).',
        );
      }
      return decoded;
    } on ProjectStorageException {
      rethrow;
    } catch (_) {
      throw ProjectStorageException(
        ProjectStorageErrorCode.corruptedJson,
        'Corrupted JSON in $fileName. The file cannot be parsed.',
      );
    }
  }

  Map<String, dynamic> _extractNovelMap(Map<String, dynamic> projectJson) {
    final nested = projectJson['novel'];
    if (nested is Map<String, dynamic>) return nested;
    if (projectJson['id'] is String && projectJson['title'] is String) {
      return projectJson;
    }
    throw const ProjectStorageException(
      ProjectStorageErrorCode.invalidProject,
      'project.json is missing novel metadata.',
    );
  }

  static String _mimeTypeForExt(String ext) {
    switch (ext) {
      case '.png':
        return 'image/png';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      case '.svg':
        return 'image/svg+xml';
      default:
        return 'application/octet-stream';
    }
  }

  NovelModel _novelFromRow(Novel row) {
    return NovelModel(
      id: row.id,
      title: row.title,
      subtitle: row.subtitle,
      author: row.author,
      coverPath: row.coverPath,
      description: row.description,
      genre: row.genre,
      status: NovelStatus.fromString(row.status),
      language: row.language,
      pov: row.pov,
      tense: row.tense,
      dialogueStyle: row.dialogueStyle,
      quotationStyle: row.quotationStyle,
      chapterWordTarget: row.chapterWordTarget,
      novelWordTarget: row.novelWordTarget,
      aiContextAllowed: row.aiContextAllowed,
      totalWordCount: row.totalWordCount,
      chapterCount: row.chapterCount,
      lastOpenedAt: row.lastOpenedAt != null
          ? DateTime.fromMillisecondsSinceEpoch(row.lastOpenedAt!, isUtc: true)
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  VolumeModel _volumeFromRow(Volume row) {
    return VolumeModel(
      id: row.id,
      novelId: row.novelId,
      title: row.title,
      description: row.description,
      position: row.position,
      collapsed: row.collapsed,
    );
  }

  ArcModel _arcFromRow(Arc row) {
    return ArcModel(
      id: row.id,
      novelId: row.novelId,
      volumeId: row.volumeId,
      title: row.title,
      description: row.description,
      position: row.position,
      collapsed: row.collapsed,
    );
  }

  ChapterModel _chapterFromRow(Chapter row) {
    return ChapterModel(
      id: row.id,
      novelId: row.novelId,
      arcId: row.arcId,
      title: row.title,
      position: row.position,
      sequenceNumber: row.sequenceNumber,
      status: ChapterStatus.fromString(row.status),
      wordCount: row.wordCount,
      summary: row.summary,
      authorNote: row.authorNote,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  CharacterModel _characterFromRow(Character row) {
    String? race;
    if (row.notes != null && row.notes!.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(row.notes!);
        if (decoded is Map<String, dynamic>) {
          race = decoded['race'] as String?;
        }
      } catch (_) {}
    }
    return CharacterModel(
      id: row.id,
      novelId: row.novelId,
      name: row.name,
      nickname: row.nickname,
      ageText: row.ageText,
      gender: row.gender,
      race: race,
      pronouns: row.pronouns,
      role: CharacterRole.fromString(row.role),
      moralAlignment: row.moralAlignment,
      status: row.status,
      appearance: row.appearance,
      personality: row.personality,
      motivation: row.motivation,
      goal: row.goal,
      fear: row.fear,
      secret: row.secret,
      flaw: row.flaw,
      strengths: row.strengths,
      weaknesses: row.weaknesses,
      backstory: row.backstory,
      arcType: row.arcType,
      arcSummary: row.arcSummary,
      portraitPath: row.portraitPath,
      notes: row.notes,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  CharacterRelationshipModel _relationshipFromRow(CharacterRelationship row) {
    return CharacterRelationshipModel(
      id: row.id,
      novelId: row.novelId,
      characterAId: row.characterAId,
      characterBId: row.characterBId,
      type: row.type,
      customLabel: row.customLabel,
      description: row.description,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  WorldCategoryModel _worldCategoryFromRow(WorldCategory row) {
    return WorldCategoryModel(
      id: row.id,
      novelId: row.novelId,
      key: row.key,
      name: row.name,
      icon: row.icon,
      position: row.position,
      isBuiltin: row.isBuiltin,
    );
  }

  WorldEntryModel _worldEntryFromRow(WorldEntry row) {
    return WorldEntryModel(
      id: row.id,
      novelId: row.novelId,
      categoryId: row.categoryId,
      parentId: row.parentId,
      name: row.name,
      subtitle: row.subtitle,
      summary: row.summary,
      coverPath: row.coverPath,
      verifiedCanon: row.verifiedCanon,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  TimelineEventModel _eventFromRow(Event row) {
    return TimelineEventModel(
      id: row.id,
      novelId: row.novelId,
      periodId: row.periodId,
      title: row.title,
      description: row.description,
      dateText: row.dateText,
      sortKey: row.sortKey,
      notes: row.notes,
      color: row.color,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  SceneCardModel _sceneFromRow(Scene row) {
    return SceneCardModel(
      id: row.id,
      novelId: row.novelId,
      arcId: row.arcId,
      chapterId: row.chapterId,
      title: row.title,
      purpose: row.purpose,
      status: row.status,
      dramaticQuestion: row.dramaticQuestion,
      openingValue: row.openingValue,
      closingValue: row.closingValue,
      desiredOutcome: row.desiredOutcome,
      notes: row.notes,
      position: row.position,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }
}
