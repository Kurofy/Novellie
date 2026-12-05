import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_provider.dart';
import '../../project_storage/application/project_storage_providers.dart';
import '../data/repositories/drift_character_repository.dart';
import '../domain/models/character_model.dart';
import '../domain/repositories/character_repository.dart';

final characterRepositoryProvider = Provider<CharacterRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftCharacterRepository(db);
});

final charactersStreamProvider =
    StreamProvider.family<List<CharacterModel>, String>((ref, novelId) {
  final repo = ref.watch(characterRepositoryProvider);
  return repo.watchCharacters(novelId);
});

final characterDetailStreamProvider =
    StreamProvider.family<CharacterModel?, String>((ref, characterId) {
  final repo = ref.watch(characterRepositoryProvider);
  return repo.watchCharacter(characterId);
});

final characterRelationshipsStreamProvider =
    StreamProvider.family<List<CharacterRelationshipModel>, String>(
        (ref, characterId) {
  final repo = ref.watch(characterRepositoryProvider);
  return repo.watchCharacterRelationships(characterId);
});

class CharacterActionsController {
  final CharacterRepository _repo;
  final void Function(String novelId)? _onNovelChanged;

  CharacterActionsController(
    this._repo, {
    void Function(String novelId)? onNovelChanged,
  }) : _onNovelChanged = onNovelChanged;

  Future<CharacterModel> createCharacter({
    required String novelId,
    required String name,
    String? nickname,
    CharacterRole role = CharacterRole.supporting,
    String? ageText,
    String? gender,
    String? race,
    String? appearance,
    String? goal,
    String? flaw,
    String? fear,
    String? secret,
    String? backstory,
    String? portraitPath,
    String? notes,
  }) async {
    final created = await _repo.createCharacter(
      novelId: novelId,
      name: name,
      nickname: nickname,
      role: role,
      ageText: ageText,
      gender: gender,
      race: race,
      appearance: appearance,
      goal: goal,
      flaw: flaw,
      fear: fear,
      secret: secret,
      backstory: backstory,
      portraitPath: portraitPath,
      notes: notes,
    );
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<void> updateCharacter(CharacterModel character) async {
    await _repo.updateCharacter(character);
    _onNovelChanged?.call(character.novelId);
  }

  Future<void> deleteCharacter(String characterId) async {
    final existing = await _repo.getCharacter(characterId);
    await _repo.deleteCharacter(characterId);
    if (existing != null) {
      _onNovelChanged?.call(existing.novelId);
    }
  }

  Future<CharacterRelationshipModel> addRelationship({
    required String novelId,
    required String characterAId,
    required String characterBId,
    required String type,
    String? customLabel,
    String? description,
  }) async {
    final created = await _repo.addRelationship(
      novelId: novelId,
      characterAId: characterAId,
      characterBId: characterBId,
      type: type,
      customLabel: customLabel,
      description: description,
    );
    _onNovelChanged?.call(novelId);
    return created;
  }

  Future<void> deleteRelationship(String relationshipId) {
    return _repo.deleteRelationship(relationshipId);
  }
}

final characterActionsControllerProvider =
    Provider<CharacterActionsController>((ref) {
  final repo = ref.watch(characterRepositoryProvider);
  return CharacterActionsController(
    repo,
    onNovelChanged: (novelId) {
      ref.read(projectStorageProvider.notifier).scheduleAutoSave(novelId);
    },
  );
});
