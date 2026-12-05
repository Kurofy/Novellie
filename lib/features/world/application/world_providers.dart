import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_provider.dart';
import '../../project_storage/application/project_storage_providers.dart';
import '../data/repositories/drift_world_repository.dart';
import '../domain/models/world_models.dart';
import '../domain/repositories/world_repository.dart';

final worldRepositoryProvider = Provider<WorldRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftWorldRepository(db);
});

final worldCategoriesStreamProvider =
    StreamProvider.family<List<WorldCategoryModel>, String>((ref, novelId) {
  final repo = ref.watch(worldRepositoryProvider);
  return repo.watchCategories(novelId);
});

final worldEntriesStreamProvider = StreamProvider.family<List<WorldEntryModel>,
    ({String novelId, String? categoryId})>((ref, args) {
  final repo = ref.watch(worldRepositoryProvider);
  return repo.watchEntries(args.novelId, categoryId: args.categoryId);
});

final worldEntryDetailStreamProvider =
    StreamProvider.family<WorldEntryModel?, String>((ref, entryId) {
  final repo = ref.watch(worldRepositoryProvider);
  return repo.watchEntry(entryId);
});

class WorldActionsController {
  final WorldRepository _repo;
  final void Function(String novelId)? _onNovelChanged;

  WorldActionsController(
    this._repo, {
    void Function(String novelId)? onNovelChanged,
  }) : _onNovelChanged = onNovelChanged;

  Future<WorldEntryModel> createEntry({
    required String novelId,
    required String categoryId,
    required String name,
    String? subtitle,
    String? summary,
    bool verifiedCanon = false,
  }) async {
    final created = await _repo.createEntry(
      novelId: novelId,
      categoryId: categoryId,
      name: name,
      subtitle: subtitle,
      summary: summary,
      verifiedCanon: verifiedCanon,
    );
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<void> updateEntry(WorldEntryModel entry) async {
    await _repo.updateEntry(entry);
    _onNovelChanged?.call(entry.novelId);
  }

  Future<void> deleteEntry(String entryId) async {
    final existing = await _repo.getEntry(entryId);
    await _repo.deleteEntry(entryId);
    if (existing != null) {
      _onNovelChanged?.call(existing.novelId);
    }
  }
}

final worldActionsControllerProvider = Provider<WorldActionsController>((ref) {
  final repo = ref.watch(worldRepositoryProvider);
  return WorldActionsController(
    repo,
    onNovelChanged: (novelId) {
      ref.read(projectStorageProvider.notifier).scheduleAutoSave(novelId);
    },
  );
});
