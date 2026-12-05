import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novellie/core/database/app_database.dart';
import 'package:novellie/core/theme/theme.dart';
import 'package:novellie/features/characters/data/repositories/drift_character_repository.dart';
import 'package:novellie/features/manuscript/data/repositories/drift_manuscript_repository.dart';
import 'package:novellie/features/novels/data/repositories/drift_novel_repository.dart';
import 'package:novellie/features/project_storage/application/project_storage_providers.dart';
import 'package:novellie/features/project_storage/data/project_directory_store.dart';
import 'package:novellie/features/project_storage/data/project_storage_service.dart';
import 'package:novellie/features/project_storage/domain/project_filename_sanitizer.dart';
import 'package:novellie/features/project_storage/domain/project_storage_models.dart';
import 'package:novellie/features/settings/application/settings_providers.dart';
import 'package:novellie/features/settings/presentation/screens/settings_screen.dart';
import 'package:novellie/features/world/data/repositories/drift_world_repository.dart';
import 'package:novellie/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProjectFilenameSanitizer', () {
    test('strips illegal characters, trims dots, and handles empty/reserved', () {
      expect(
        ProjectFilenameSanitizer.sanitizeFolderName('A: New / World*? "2026"'),
        'A_New_World_2026',
      );
      expect(
        ProjectFilenameSanitizer.sanitizeFolderName('   ...   '),
        'Untitled_Novel',
      );
      expect(
        ProjectFilenameSanitizer.sanitizeFolderName('', fallbackId: 'abcdef1234'),
        'Untitled_Novel_abcdef',
      );
      expect(
        ProjectFilenameSanitizer.sanitizeFolderName('CON'),
        'novel_CON',
      );
    });
  });

  group('ProjectStorageService save, rename, validate, and import', () {
    late AppDatabase db;
    late Directory tempRoot;
    late Directory tempAssets;
    late ProjectStorageService service;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempRoot = await Directory.systemTemp.createTemp('novellie_root_');
      tempAssets = await Directory.systemTemp.createTemp('novellie_assets_');
      service = ProjectStorageService(
        db,
        const LocalFsDirectoryStore(),
        assetsDirResolver: () async => tempAssets,
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
      if (await tempAssets.exists()) {
        await tempAssets.delete(recursive: true);
      }
    });

    test('saves expected folder tree, renames on title change, and imports with conflicts',
        () async {
      final novelRepo = DriftNovelRepository(db);
      final manuscriptRepo = DriftManuscriptRepository(db);
      final charRepo = DriftCharacterRepository(db);
      final worldRepo = DriftWorldRepository(db);

      final coverSource = File(p.join(tempAssets.path, 'cover.png'));
      await coverSource.writeAsBytes(<int>[137, 80, 78, 71]);

      final novel = await novelRepo.createNovel(
        title: 'Star: Fall / Part 1',
        genre: 'Sci-Fi',
        description: 'A quiet galaxy awakens.',
        coverPath: coverSource.path,
      );
      final chapter = await manuscriptRepo.createChapter(
        novel.id,
        title: 'Prologue',
      );
      await manuscriptRepo.saveChapterContent(
        chapter.id,
        deltaJson: '[{"insert":"Hello cosmos\\n"}]',
        plainText: 'Hello cosmos',
        wordCount: 2,
        charCount: 12,
      );
      final character = await charRepo.createCharacter(
        novelId: novel.id,
        name: 'Lyra Vance',
      );
      final categories = await worldRepo.watchCategories(novel.id).first;
      final worldEntry = await worldRepo.createEntry(
        novelId: novel.id,
        categoryId: categories.first.id,
        name: 'Citadel Nine',
        summary: 'Orbital archive.',
      );

      final save1 = await service.saveNovelToFolder(
        novelId: novel.id,
        rootUriOrPath: tempRoot.path,
      );
      expect(save1.folderName, 'Star_Fall_Part_1');
      expect(
        await File(p.join(tempRoot.path, 'Star_Fall_Part_1', 'project.json'))
            .exists(),
        isTrue,
      );
      expect(
        await File(
          p.join(
            tempRoot.path,
            'Star_Fall_Part_1',
            'chapters',
            'chapter_${chapter.id}.json',
          ),
        ).exists(),
        isTrue,
      );
      expect(
        await File(
          p.join(
            tempRoot.path,
            'Star_Fall_Part_1',
            'characters',
            'char_${character.id}.json',
          ),
        ).exists(),
        isTrue,
      );
      expect(
        await File(
          p.join(
            tempRoot.path,
            'Star_Fall_Part_1',
            'world',
            'world_${worldEntry.id}.json',
          ),
        ).exists(),
        isTrue,
      );
      final assetFiles =
          await Directory(p.join(tempRoot.path, 'Star_Fall_Part_1', 'assets'))
              .list()
              .toList();
      expect(assetFiles, isNotEmpty);

      // Rename novel title -> folder renames cleanly.
      await novelRepo.updateNovel(novel.copyWith(title: 'Starfall Revised'));
      final save2 = await service.saveNovelToFolder(
        novelId: novel.id,
        rootUriOrPath: tempRoot.path,
        previousFolderName: save1.folderName,
      );
      expect(save2.folderName, 'Starfall_Revised');
      expect(
        await Directory(p.join(tempRoot.path, 'Star_Fall_Part_1')).exists(),
        isFalse,
      );
      expect(
        await Directory(p.join(tempRoot.path, 'Starfall_Revised')).exists(),
        isTrue,
      );

      // Inspect detects conflict with existing novel.
      final projectDir = PickedDirectory(
        uriOrPath: p.join(tempRoot.path, 'Starfall_Revised'),
        displayName: 'Starfall_Revised',
      );
      final preview = await service.inspectProjectFolder(projectDir);
      expect(preview.hasConflict, isTrue);
      expect(preview.chapterCount, 1);
      expect(preview.characterCount, 1);
      expect(preview.worldEntryCount, 1);

      // Keep Both imports a duplicate with fresh IDs.
      final importedCopy = await service.importProjectFolder(
        preview: preview,
        resolution: ProjectConflictResolution.keepBoth,
      );
      expect(importedCopy.novelId, isNot(equals(novel.id)));
      final allNovels = await novelRepo.getNovels();
      expect(allNovels.length, 2);

      // Overwrite replaces existing novel cleanly.
      final overwritten = await service.importProjectFolder(
        preview: preview,
        resolution: ProjectConflictResolution.overwrite,
      );
      expect(overwritten.novelId, novel.id);
      expect(overwritten.wasOverwritten, isTrue);
    });

    test('rejects missing or corrupted project.json cleanly', () async {
      final emptyFolder = await Directory(p.join(tempRoot.path, 'Empty')).create();
      expect(
        () => service.inspectProjectFolder(
          PickedDirectory(uriOrPath: emptyFolder.path, displayName: 'Empty'),
        ),
        throwsA(
          isA<ProjectStorageException>().having(
            (e) => e.code,
            'code',
            ProjectStorageErrorCode.invalidProject,
          ),
        ),
      );

      final badFile = File(p.join(emptyFolder.path, 'project.json'));
      await badFile.writeAsString('{corrupted json');
      expect(
        () => service.inspectProjectFolder(
          PickedDirectory(uriOrPath: emptyFolder.path, displayName: 'Empty'),
        ),
        throwsA(
          isA<ProjectStorageException>().having(
            (e) => e.code,
            'code',
            ProjectStorageErrorCode.corruptedJson,
          ),
        ),
      );
    });

    test('debounced auto-save persists changes after debounce window', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final novelRepo = DriftNovelRepository(db);
      final novel = await novelRepo.createNovel(title: 'AutoSave Novel');

      final notifier = ProjectStorageNotifier(
        serviceGetter: () => service,
        store: const LocalFsDirectoryStore(),
        prefs: prefs,
      );
      addTearDown(notifier.dispose);

      await notifier.setRootDirectory(
        PickedDirectory(uriOrPath: tempRoot.path, displayName: 'TempRoot'),
      );
      notifier.scheduleAutoSave(
        novel.id,
        debounce: const Duration(milliseconds: 50),
      );
      expect(notifier.state.statusFor(novel.id), NovelFolderSaveStatus.unsaved);

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(notifier.state.statusFor(novel.id), NovelFolderSaveStatus.saved);

      final projectJsonFile =
          File(p.join(tempRoot.path, 'AutoSave_Novel', 'project.json'));
      expect(await projectJsonFile.exists(), isTrue);
      final decoded =
          jsonDecode(await projectJsonFile.readAsString()) as Map<String, dynamic>;
      expect((decoded['novel'] as Map<String, dynamic>)['title'], 'AutoSave Novel');
    });
  });

  group('SettingsScreen Local Project Storage UI', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    testWidgets('shows Root Save Directory and persists Auto-Save toggle',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Local Project Storage'), 300);
      expect(find.text('Root Save Directory'), findsOneWidget);
      expect(find.text('Select Folder'), findsOneWidget);
      expect(find.text('Auto-Save to Folder'), findsOneWidget);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(prefs.getBool('project_auto_save_enabled'), isFalse);
    });
  });
}
