import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/database/database_provider.dart';
import '../../settings/application/settings_providers.dart';
import '../data/project_directory_store.dart';
import '../data/project_storage_service.dart';
import '../domain/project_storage_models.dart';

enum NovelFolderSaveStatus {
  idle,
  unsaved,
  saving,
  saved,
  error,
}

class ProjectStorageState {
  final String? rootDirectoryUri;
  final String? rootDirectoryLabel;
  final bool autoSaveEnabled;
  final Map<String, String> novelFolderNames;
  final Map<String, NovelFolderSaveStatus> saveStatuses;
  final Map<String, DateTime> lastSavedAt;
  final Map<String, String> lastErrors;

  const ProjectStorageState({
    this.rootDirectoryUri,
    this.rootDirectoryLabel,
    this.autoSaveEnabled = true,
    this.novelFolderNames = const <String, String>{},
    this.saveStatuses = const <String, NovelFolderSaveStatus>{},
    this.lastSavedAt = const <String, DateTime>{},
    this.lastErrors = const <String, String>{},
  });

  bool get hasRootDirectory =>
      rootDirectoryUri != null && rootDirectoryUri!.trim().isNotEmpty;

  String get displayDirectory =>
      rootDirectoryLabel ??
      (rootDirectoryUri != null
          ? LocalFsDirectoryStore.formatDisplayLabel(rootDirectoryUri!)
          : '');

  NovelFolderSaveStatus statusFor(String novelId) =>
      saveStatuses[novelId] ?? NovelFolderSaveStatus.idle;

  DateTime? lastSavedFor(String novelId) => lastSavedAt[novelId];

  String? errorFor(String novelId) => lastErrors[novelId];

  String? folderNameFor(String novelId) => novelFolderNames[novelId];

  ProjectStorageState copyWith({
    String? rootDirectoryUri,
    bool clearRootDirectory = false,
    String? rootDirectoryLabel,
    bool? autoSaveEnabled,
    Map<String, String>? novelFolderNames,
    Map<String, NovelFolderSaveStatus>? saveStatuses,
    Map<String, DateTime>? lastSavedAt,
    Map<String, String>? lastErrors,
  }) {
    return ProjectStorageState(
      rootDirectoryUri: clearRootDirectory
          ? null
          : (rootDirectoryUri ?? this.rootDirectoryUri),
      rootDirectoryLabel: clearRootDirectory
          ? null
          : (rootDirectoryLabel ?? this.rootDirectoryLabel),
      autoSaveEnabled: autoSaveEnabled ?? this.autoSaveEnabled,
      novelFolderNames: novelFolderNames ?? this.novelFolderNames,
      saveStatuses: saveStatuses ?? this.saveStatuses,
      lastSavedAt: lastSavedAt ?? this.lastSavedAt,
      lastErrors: lastErrors ?? this.lastErrors,
    );
  }
}

class ProjectStorageNotifier extends StateNotifier<ProjectStorageState> {
  static const String _keyRootUri = 'project_root_dir_uri';
  static const String _keyRootLabel = 'project_root_dir_label';
  static const String _keyAutoSave = 'project_auto_save_enabled';
  static const String _keyFolderMap = 'project_folder_names_json';
  static const Duration defaultDebounce = Duration(milliseconds: 2500);

  final SharedPreferences? _prefs;
  final ProjectStorageService Function() _serviceGetter;
  final ProjectDirectoryStore _store;

  final Map<String, Timer> _debounceTimers = <String, Timer>{};
  final Set<String> _activeSaves = <String>{};
  final Set<String> _queuedResaves = <String>{};

  ProjectStorageNotifier({
    required ProjectStorageService Function() serviceGetter,
    required ProjectDirectoryStore store,
    SharedPreferences? prefs,
  })  : _prefs = prefs,
        _serviceGetter = serviceGetter,
        _store = store,
        super(_initialState(prefs)) {
    if (prefs == null) {
      unawaited(_loadAsync());
    }
  }

  static ProjectStorageState _initialState(SharedPreferences? prefs) {
    if (prefs == null) return const ProjectStorageState();
    return ProjectStorageState(
      rootDirectoryUri: prefs.getString(_keyRootUri),
      rootDirectoryLabel: prefs.getString(_keyRootLabel),
      autoSaveEnabled: prefs.getBool(_keyAutoSave) ?? true,
      novelFolderNames: _decodeFolderMap(prefs.getString(_keyFolderMap)),
    );
  }

  static Map<String, String> _decodeFolderMap(String? raw) {
    if (raw == null || raw.isEmpty) return const <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Map<String, String>.unmodifiable(<String, String>{
          for (final entry in decoded.entries)
            if (entry.value is String) entry.key: entry.value as String,
        });
      }
    } catch (_) {}
    return const <String, String>{};
  }

  Future<void> _loadAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = ProjectStorageState(
        rootDirectoryUri: prefs.getString(_keyRootUri),
        rootDirectoryLabel: prefs.getString(_keyRootLabel),
        autoSaveEnabled: prefs.getBool(_keyAutoSave) ?? true,
        novelFolderNames: _decodeFolderMap(prefs.getString(_keyFolderMap)),
      );
    } catch (e) {
      debugPrint('Failed to load project storage settings: $e');
    }
  }

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<PickedDirectory?> pickRootDirectory({String? dialogTitle}) async {
    final picked = await _store.pickDirectory(
      dialogTitle: dialogTitle ?? 'Select Root Save Directory',
    );
    if (picked == null) return null;
    await setRootDirectory(picked);
    return picked;
  }

  Future<void> setRootDirectory(PickedDirectory directory) async {
    state = state.copyWith(
      rootDirectoryUri: directory.uriOrPath,
      rootDirectoryLabel: directory.displayName,
    );
    final prefs = await _getPrefs();
    await prefs.setString(_keyRootUri, directory.uriOrPath);
    await prefs.setString(_keyRootLabel, directory.displayName);
  }

  Future<void> clearRootDirectory() async {
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    state = state.copyWith(clearRootDirectory: true);
    final prefs = await _getPrefs();
    await prefs.remove(_keyRootUri);
    await prefs.remove(_keyRootLabel);
  }

  Future<void> setAutoSaveEnabled(bool enabled) async {
    if (!enabled) {
      for (final timer in _debounceTimers.values) {
        timer.cancel();
      }
      _debounceTimers.clear();
    }
    state = state.copyWith(autoSaveEnabled: enabled);
    final prefs = await _getPrefs();
    await prefs.setBool(_keyAutoSave, enabled);
  }

  void markUnsaved(String novelId) {
    if (novelId.isEmpty || !state.hasRootDirectory) return;
    if (state.statusFor(novelId) == NovelFolderSaveStatus.saving) return;
    _setStatus(novelId, NovelFolderSaveStatus.unsaved);
  }

  /// Schedules a debounced background folder save for [novelId].
  void scheduleAutoSave(
    String novelId, {
    Duration debounce = defaultDebounce,
  }) {
    if (novelId.isEmpty || !state.autoSaveEnabled || !state.hasRootDirectory) {
      return;
    }

    if (state.statusFor(novelId) != NovelFolderSaveStatus.saving) {
      _setStatus(novelId, NovelFolderSaveStatus.unsaved);
    }

    _debounceTimers[novelId]?.cancel();
    _debounceTimers[novelId] = Timer(debounce, () {
      _debounceTimers.remove(novelId);
      unawaited(saveNovel(novelId, isAutoSave: true));
    });
  }

  /// Immediately runs any pending auto-save when switching chapters/screens.
  Future<void> flushAutoSave(String novelId) async {
    if (novelId.isEmpty || !state.autoSaveEnabled || !state.hasRootDirectory) {
      return;
    }
    final pending = _debounceTimers.remove(novelId);
    final hasUnsaved = state.statusFor(novelId) == NovelFolderSaveStatus.unsaved;
    if (pending != null) {
      pending.cancel();
      await saveNovel(novelId, isAutoSave: true);
    } else if (hasUnsaved) {
      await saveNovel(novelId, isAutoSave: true);
    }
  }

  Future<ProjectSaveResult?> saveNovel(
    String novelId, {
    bool isAutoSave = false,
  }) async {
    final rootUri = state.rootDirectoryUri;
    if (rootUri == null || rootUri.trim().isEmpty) {
      if (isAutoSave) return null;
      throw const ProjectStorageException(
        ProjectStorageErrorCode.noRootDirectory,
        'No Root Save Directory is configured yet.',
      );
    }

    _debounceTimers.remove(novelId)?.cancel();

    if (_activeSaves.contains(novelId)) {
      _queuedResaves.add(novelId);
      return null;
    }

    _activeSaves.add(novelId);
    _setStatus(novelId, NovelFolderSaveStatus.saving, clearError: true);

    try {
      final result = await _serviceGetter().saveNovelToFolder(
        novelId: novelId,
        rootUriOrPath: rootUri,
        previousFolderName: state.folderNameFor(novelId),
      );
      if (!mounted) return result;

      final nextFolders = Map<String, String>.from(state.novelFolderNames)
        ..[novelId] = result.folderName;
      final nextStatuses =
          Map<String, NovelFolderSaveStatus>.from(state.saveStatuses)
            ..[novelId] = NovelFolderSaveStatus.saved;
      final nextSavedAt = Map<String, DateTime>.from(state.lastSavedAt)
        ..[novelId] = result.savedAt;
      final nextErrors = Map<String, String>.from(state.lastErrors)
        ..remove(novelId);

      state = state.copyWith(
        novelFolderNames: Map<String, String>.unmodifiable(nextFolders),
        saveStatuses:
            Map<String, NovelFolderSaveStatus>.unmodifiable(nextStatuses),
        lastSavedAt: Map<String, DateTime>.unmodifiable(nextSavedAt),
        lastErrors: Map<String, String>.unmodifiable(nextErrors),
      );

      final prefs = await _getPrefs();
      await prefs.setString(_keyFolderMap, jsonEncode(nextFolders));
      return result;
    } catch (e) {
      final message = e is ProjectStorageException
          ? e.message
          : 'Failed to save novel folder: $e';
      if (mounted) {
        _setStatus(novelId, NovelFolderSaveStatus.error, error: message);
      }
      if (!isAutoSave) rethrow;
      return null;
    } finally {
      _activeSaves.remove(novelId);
      if (_queuedResaves.remove(novelId) && mounted) {
        unawaited(saveNovel(novelId, isAutoSave: true));
      }
    }
  }

  Future<PickedDirectory?> pickProjectFolderToImport({
    String? dialogTitle,
  }) async {
    return _store.pickDirectory(
      dialogTitle: dialogTitle ?? 'Select Novel Project Folder',
    );
  }

  Future<ProjectImportPreview> inspectProjectFolder(
    PickedDirectory directory,
  ) {
    return _serviceGetter().inspectProjectFolder(directory);
  }

  Future<ProjectImportResult> importProject({
    required ProjectImportPreview preview,
    required ProjectConflictResolution resolution,
  }) {
    return _serviceGetter().importProjectFolder(
      preview: preview,
      resolution: resolution,
    );
  }

  void _setStatus(
    String novelId,
    NovelFolderSaveStatus status, {
    String? error,
    bool clearError = false,
  }) {
    if (!mounted) return;
    final nextStatuses =
        Map<String, NovelFolderSaveStatus>.from(state.saveStatuses)
          ..[novelId] = status;
    final nextErrors = Map<String, String>.from(state.lastErrors);
    if (clearError) {
      nextErrors.remove(novelId);
    } else if (error != null) {
      nextErrors[novelId] = error;
    }
    state = state.copyWith(
      saveStatuses:
          Map<String, NovelFolderSaveStatus>.unmodifiable(nextStatuses),
      lastErrors: Map<String, String>.unmodifiable(nextErrors),
    );
  }

  @override
  void dispose() {
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    super.dispose();
  }
}

final projectDirectoryStoreProvider = Provider<ProjectDirectoryStore>((ref) {
  return const AdaptiveProjectDirectoryStore();
});

final projectStorageServiceProvider = Provider<ProjectStorageService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final store = ref.watch(projectDirectoryStoreProvider);
  return ProjectStorageService(db, store);
});

final projectStorageProvider =
    StateNotifierProvider<ProjectStorageNotifier, ProjectStorageState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final store = ref.watch(projectDirectoryStoreProvider);
  return ProjectStorageNotifier(
    serviceGetter: () => ref.read(projectStorageServiceProvider),
    store: store,
    prefs: prefs,
  );
});
