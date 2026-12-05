enum ProjectStorageErrorCode {
  noRootDirectory,
  permissionDenied,
  folderNotFound,
  invalidProject,
  corruptedJson,
  ioError,
}

class ProjectStorageException implements Exception {
  final ProjectStorageErrorCode code;
  final String message;

  const ProjectStorageException(this.code, this.message);

  @override
  String toString() => message;
}

class PickedDirectory {
  final String uriOrPath;
  final String displayName;

  const PickedDirectory({
    required this.uriOrPath,
    required this.displayName,
  });

  bool get isSafUri => uriOrPath.startsWith('content://');
}

class ProjectSaveResult {
  final String novelId;
  final String folderName;
  final String locationLabel;
  final DateTime savedAt;
  final int chapterCount;
  final int characterCount;
  final int worldEntryCount;

  const ProjectSaveResult({
    required this.novelId,
    required this.folderName,
    required this.locationLabel,
    required this.savedAt,
    required this.chapterCount,
    required this.characterCount,
    required this.worldEntryCount,
  });
}

enum ProjectConflictResolution {
  overwrite,
  keepBoth,
  cancel,
}

class ProjectImportPreview {
  final PickedDirectory directory;
  final String novelId;
  final String title;
  final String? genre;
  final int volumeCount;
  final int chapterCount;
  final int characterCount;
  final int worldEntryCount;
  final int formatVersion;
  final String? existingNovelIdById;
  final String? existingNovelIdByTitle;
  final String? existingNovelTitle;

  const ProjectImportPreview({
    required this.directory,
    required this.novelId,
    required this.title,
    this.genre,
    required this.volumeCount,
    required this.chapterCount,
    required this.characterCount,
    required this.worldEntryCount,
    required this.formatVersion,
    this.existingNovelIdById,
    this.existingNovelIdByTitle,
    this.existingNovelTitle,
  });

  bool get hasConflict =>
      existingNovelIdById != null || existingNovelIdByTitle != null;

  String? get conflictingNovelId =>
      existingNovelIdById ?? existingNovelIdByTitle;
}

class ProjectImportResult {
  final String novelId;
  final String title;
  final int chapterCount;
  final int characterCount;
  final int worldEntryCount;
  final bool wasOverwritten;

  const ProjectImportResult({
    required this.novelId,
    required this.title,
    required this.chapterCount,
    required this.characterCount,
    required this.worldEntryCount,
    required this.wasOverwritten,
  });
}
