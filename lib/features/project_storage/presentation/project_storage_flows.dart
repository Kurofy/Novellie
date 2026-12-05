import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/router/routes.dart';
import '../../../core/theme/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../novels/application/novel_providers.dart';
import '../application/project_storage_providers.dart';
import '../domain/project_storage_models.dart';

/// Saves a novel to the configured Root Save Directory, prompting to pick one first if unset.
Future<ProjectSaveResult?> runManualSaveProjectFlow(
  BuildContext context,
  WidgetRef ref, {
  required String novelId,
  Future<void> Function()? beforeSave,
}) async {
  final isIndo = AppLocalizations.of(context)?.localeName == 'id';
  final notifier = ref.read(projectStorageProvider.notifier);

  if (beforeSave != null) {
    await beforeSave();
  }
  if (!context.mounted) return null;

  if (!ref.read(projectStorageProvider).hasRootDirectory) {
    final shouldPick = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isIndo ? 'Pilih Folder Penyimpanan Utama' : 'Choose Root Save Directory',
        ),
        content: Text(
          isIndo
              ? 'Belum ada folder penyimpanan lokal yang diatur. Pilih folder (misalnya Documents atau Download) untuk menyimpan proyek novel Anda.'
              : 'No local save folder is configured yet. Choose a folder (such as Documents or Download) where Novellie should save your novel folders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isIndo ? 'Batal' : 'Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Symbols.file_open, size: 18),
            label: Text(isIndo ? 'Pilih Folder' : 'Select Folder'),
          ),
        ],
      ),
    );
    if (shouldPick != true || !context.mounted) return null;

    try {
      final picked = await notifier.pickRootDirectory(
        dialogTitle: isIndo
            ? 'Pilih Folder Penyimpanan Utama'
            : 'Select Root Save Directory',
      );
      if (picked == null || !context.mounted) return null;
    } on ProjectStorageException catch (e) {
      if (context.mounted) {
        _showErrorSnack(context, e.message);
      }
      return null;
    }
  }

  try {
    final result = await notifier.saveNovel(novelId, isAutoSave: false);
    if (!context.mounted || result == null) return result;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isIndo
              ? 'Disimpan ke ${result.folderName}'
              : 'Saved to ${result.folderName}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    return result;
  } on ProjectStorageException catch (e) {
    if (!context.mounted) return null;
    if (e.code == ProjectStorageErrorCode.permissionDenied ||
        e.code == ProjectStorageErrorCode.folderNotFound) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: context.colors.error,
          action: SnackBarAction(
            label: isIndo ? 'Pilih Ulang' : 'Re-select',
            textColor: context.colors.onPrimary,
            onPressed: () {
              unawaited(notifier.pickRootDirectory());
            },
          ),
        ),
      );
    } else {
      _showErrorSnack(context, e.message);
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      _showErrorSnack(
        context,
        isIndo ? 'Gagal menyimpan proyek: $e' : 'Failed to save project: $e',
      );
    }
    return null;
  }
}

/// Lets the user pick an existing novel project folder, handles conflicts, and opens it.
Future<ProjectImportResult?> runImportProjectFlow(
  BuildContext context,
  WidgetRef ref,
) async {
  final isIndo = AppLocalizations.of(context)?.localeName == 'id';
  final notifier = ref.read(projectStorageProvider.notifier);

  final PickedDirectory? picked;
  try {
    picked = await notifier.pickProjectFolderToImport(
      dialogTitle:
          isIndo ? 'Pilih Folder Proyek Novel' : 'Select Novel Project Folder',
    );
  } on ProjectStorageException catch (e) {
    if (context.mounted) {
      _showErrorSnack(context, e.message);
    }
    return null;
  }

  if (picked == null || !context.mounted) return null;

  final ProjectImportPreview preview;
  try {
    preview = await notifier.inspectProjectFolder(picked);
  } on ProjectStorageException catch (e) {
    if (context.mounted) {
      _showErrorSnack(context, e.message);
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      _showErrorSnack(
        context,
        isIndo ? 'Folder proyek tidak valid: $e' : 'Invalid project folder: $e',
      );
    }
    return null;
  }

  if (!context.mounted) return null;

  var resolution = ProjectConflictResolution.keepBoth;
  if (preview.hasConflict) {
    final chosen = await showDialog<ProjectConflictResolution>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isIndo ? 'Novel Sudah Ada' : 'Novel Already Exists',
        ),
        content: Text(
          isIndo
              ? '"${preview.title}" (${preview.chapterCount} bab, ${preview.characterCount} karakter) cocok dengan novel "${preview.existingNovelTitle ?? preview.title}" di aplikasi. Pilih tindakan:'
              : '"${preview.title}" (${preview.chapterCount} chapters, ${preview.characterCount} characters) matches existing novel "${preview.existingNovelTitle ?? preview.title}". Choose how to import:',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(ProjectConflictResolution.cancel),
            child: Text(isIndo ? 'Batal' : 'Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(ProjectConflictResolution.keepBoth),
            child: Text(isIndo ? 'Simpan Keduanya' : 'Keep Both'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(ctx).pop(ProjectConflictResolution.overwrite),
            child: Text(isIndo ? 'Timpa yang Ada' : 'Overwrite'),
          ),
        ],
      ),
    );
    if (chosen == null || chosen == ProjectConflictResolution.cancel) {
      return null;
    }
    resolution = chosen;
  }

  if (!context.mounted) return null;

  try {
    final imported = await notifier.importProject(
      preview: preview,
      resolution: resolution,
    );
    ref.read(activeNovelIdProvider.notifier).state = imported.novelId;
    ref.invalidate(novelListStreamProvider);

    if (!context.mounted) return imported;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isIndo
              ? 'Berhasil memuat "${imported.title}" (${imported.chapterCount} bab).'
              : 'Loaded "${imported.title}" (${imported.chapterCount} chapters).',
        ),
      ),
    );
    unawaited(context.push(Routes.novelWorkspace(imported.novelId)));
    return imported;
  } on ProjectStorageException catch (e) {
    if (context.mounted) {
      _showErrorSnack(context, e.message);
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      _showErrorSnack(
        context,
        isIndo ? 'Gagal mengimpor novel: $e' : 'Failed to import novel: $e',
      );
    }
    return null;
  }
}

void _showErrorSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: context.colors.error,
    ),
  );
}
