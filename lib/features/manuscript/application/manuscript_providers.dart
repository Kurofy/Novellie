import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_provider.dart';
import '../../project_storage/application/project_storage_providers.dart';
import '../data/repositories/drift_manuscript_repository.dart';
import '../domain/models/manuscript_models.dart';
import '../domain/repositories/manuscript_repository.dart';

final manuscriptRepositoryProvider = Provider<ManuscriptRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftManuscriptRepository(db);
});

final volumesStreamProvider =
    StreamProvider.family<List<VolumeModel>, String>((ref, novelId) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return repo.watchVolumes(novelId);
});

final arcsStreamProvider =
    StreamProvider.family<List<ArcModel>, String>((ref, novelId) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return repo.watchArcs(novelId);
});

final chaptersStreamProvider =
    StreamProvider.family<List<ChapterModel>, String>((ref, novelId) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return repo.watchChapters(novelId);
});

final chapterDetailStreamProvider =
    StreamProvider.family<ChapterModel?, String>((ref, chapterId) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return repo.watchChapter(chapterId);
});

final chapterContentStreamProvider =
    StreamProvider.family<ChapterContentModel?, String>((ref, chapterId) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return repo.watchChapterContent(chapterId);
});

class ManuscriptActionsController {
  final ManuscriptRepository _repo;
  final void Function(String novelId)? _onNovelChanged;

  ManuscriptActionsController(
    this._repo, {
    void Function(String novelId)? onNovelChanged,
  }) : _onNovelChanged = onNovelChanged;

  Future<VolumeModel> createVolume(String novelId, String title) async {
    final created = await _repo.createVolume(novelId, title);
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<ArcModel> createArc(
    String novelId,
    String volumeId,
    String title,
  ) async {
    final created = await _repo.createArc(novelId, volumeId, title);
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<ChapterModel> createChapter(
    String novelId, {
    String? arcId,
    String? title,
  }) async {
    final created = await _repo.createChapter(novelId, arcId: arcId, title: title);
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<void> updateChapter(ChapterModel chapter) async {
    await _repo.updateChapter(chapter);
    _onNovelChanged?.call(chapter.novelId);
  }

  Future<void> deleteChapter(String chapterId) async {
    final chapter = await _repo.getChapter(chapterId);
    await _repo.deleteChapter(chapterId);
    if (chapter != null) {
      _onNovelChanged?.call(chapter.novelId);
    }
  }

  Future<void> saveChapterContent(
    String chapterId, {
    required String deltaJson,
    required String plainText,
    required int wordCount,
    required int charCount,
  }) async {
    await _repo.saveChapterContent(
      chapterId,
      deltaJson: deltaJson,
      plainText: plainText,
      wordCount: wordCount,
      charCount: charCount,
    );
    final chapter = await _repo.getChapter(chapterId);
    if (chapter != null) {
      _onNovelChanged?.call(chapter.novelId);
    }
  }
}

final manuscriptActionsControllerProvider =
    Provider<ManuscriptActionsController>((ref) {
  final repo = ref.watch(manuscriptRepositoryProvider);
  return ManuscriptActionsController(
    repo,
    onNovelChanged: (novelId) {
      ref.read(projectStorageProvider.notifier).scheduleAutoSave(novelId);
    },
  );
});
