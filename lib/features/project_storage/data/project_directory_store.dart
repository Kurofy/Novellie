import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../domain/project_storage_models.dart';

/// Abstracts local filesystem and Android SAF tree URI directory operations.
abstract class ProjectDirectoryStore {
  Future<PickedDirectory?> pickDirectory({String? dialogTitle});

  Future<bool> hasAccess(String rootUriOrPath);

  Future<bool> subdirectoryExists(String rootUriOrPath, String name);

  Future<String> ensureSubdirectory(String rootUriOrPath, String name);

  Future<bool> renameSubdirectory(
    String rootUriOrPath,
    String oldName,
    String newName,
  );

  Future<void> writeStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    String content,
  );

  Future<void> writeBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  });

  Future<String?> readStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  );

  Future<Uint8List?> readBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  );

  Future<List<String>> listFileNames(
    String rootUriOrPath,
    List<String> relativeDirSegments,
  );

  Future<void> deleteFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  );
}

class LocalFsDirectoryStore implements ProjectDirectoryStore {
  const LocalFsDirectoryStore();

  @override
  Future<PickedDirectory?> pickDirectory({String? dialogTitle}) async {
    final selected = await FilePicker.platform.getDirectoryPath(
      dialogTitle: dialogTitle,
    );
    if (selected == null || selected.trim().isEmpty) return null;
    return PickedDirectory(
      uriOrPath: selected,
      displayName: formatDisplayLabel(selected),
    );
  }

  @override
  Future<bool> hasAccess(String rootUriOrPath) async {
    try {
      final dir = Directory(rootUriOrPath);
      if (!await dir.exists()) return false;
      // Probe read access to detect revoked directory permissions.
      await dir.list(followLinks: false).take(1).toList();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<bool> subdirectoryExists(String rootUriOrPath, String name) async {
    return Directory(p.join(rootUriOrPath, name)).exists();
  }

  @override
  Future<String> ensureSubdirectory(String rootUriOrPath, String name) async {
    try {
      final dir = Directory(p.join(rootUriOrPath, name));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir.path;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<bool> renameSubdirectory(
    String rootUriOrPath,
    String oldName,
    String newName,
  ) async {
    if (oldName == newName) return true;
    try {
      final oldDir = Directory(p.join(rootUriOrPath, oldName));
      if (!await oldDir.exists()) return false;
      final newDir = Directory(p.join(rootUriOrPath, newName));
      if (await newDir.exists()) return false;
      await oldDir.rename(newDir.path);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<void> writeStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    String content,
  ) async {
    try {
      final file = File(p.joinAll(<String>[rootUriOrPath, ...relativeSegments]));
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      // Write to temp sibling then rename to prevent partial writes on crash.
      final tempFile = File('${file.path}.tmp');
      await tempFile.writeAsString(content, flush: true);
      await tempFile.rename(file.path);
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<void> writeBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  }) async {
    try {
      final file = File(p.joinAll(<String>[rootUriOrPath, ...relativeSegments]));
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsBytes(bytes, flush: true);
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<String?> readStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    try {
      final file = File(p.joinAll(<String>[rootUriOrPath, ...relativeSegments]));
      if (!await file.exists()) return null;
      return await file.readAsString();
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<Uint8List?> readBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    try {
      final file = File(p.joinAll(<String>[rootUriOrPath, ...relativeSegments]));
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<List<String>> listFileNames(
    String rootUriOrPath,
    List<String> relativeDirSegments,
  ) async {
    try {
      final dir = Directory(
        p.joinAll(<String>[rootUriOrPath, ...relativeDirSegments]),
      );
      if (!await dir.exists()) return const <String>[];
      final names = <String>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          names.add(p.basename(entity.path));
        }
      }
      names.sort();
      return names;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<void> deleteFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    try {
      final file = File(p.joinAll(<String>[rootUriOrPath, ...relativeSegments]));
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  static ProjectStorageException _mapFsError(FileSystemException e) {
    final code = e.osError?.errorCode;
    // POSIX EACCES (13) / EPERM (1), Windows ERROR_ACCESS_DENIED (5).
    if (code == 13 || code == 1 || code == 5) {
      return const ProjectStorageException(
        ProjectStorageErrorCode.permissionDenied,
        'Storage permission denied. Re-select the save directory in Settings.',
      );
    }
    // POSIX ENOENT (2) / Windows ERROR_FILE_NOT_FOUND (2) / ERROR_PATH_NOT_FOUND (3).
    if (code == 2 || code == 3) {
      return const ProjectStorageException(
        ProjectStorageErrorCode.folderNotFound,
        'The save folder could not be found. It may have been moved or deleted.',
      );
    }
    // POSIX ENOSPC (28).
    if (code == 28) {
      return const ProjectStorageException(
        ProjectStorageErrorCode.ioError,
        'Not enough storage space to save this novel.',
      );
    }
    return ProjectStorageException(
      ProjectStorageErrorCode.ioError,
      'Storage error: ${e.message}',
    );
  }

  static String formatDisplayLabel(String uriOrPath) {
    if (uriOrPath.startsWith('content://')) {
      final decoded = Uri.decodeComponent(uriOrPath);
      final marker = decoded.lastIndexOf(':');
      if (marker >= 0 && marker + 1 < decoded.length) {
        return decoded.substring(marker + 1);
      }
      return decoded;
    }
    return uriOrPath;
  }
}

/// Bridges Android 11+ Scoped Storage (SAF) tree URIs via platform MethodChannel,
/// falling back to LocalFsDirectoryStore for non-SAF paths or non-Android hosts.
class AdaptiveProjectDirectoryStore implements ProjectDirectoryStore {
  static const MethodChannel _channel =
      MethodChannel('com.novellie.novellie/project_saf');

  final LocalFsDirectoryStore _local = const LocalFsDirectoryStore();

  const AdaptiveProjectDirectoryStore();

  bool _useSaf(String uriOrPath) =>
      Platform.isAndroid && uriOrPath.startsWith('content://');

  @override
  Future<PickedDirectory?> pickDirectory({String? dialogTitle}) async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>(
          'pickDirectory',
        );
        if (raw == null) return null;
        final uri = raw['uri'] as String?;
        if (uri == null || uri.isEmpty) return null;
        final displayName = (raw['displayName'] as String?) ??
            LocalFsDirectoryStore.formatDisplayLabel(uri);
        return PickedDirectory(uriOrPath: uri, displayName: displayName);
      } on PlatformException catch (e) {
        throw _mapPlatformError(e);
      }
    }
    return _local.pickDirectory(dialogTitle: dialogTitle);
  }

  @override
  Future<bool> hasAccess(String rootUriOrPath) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.hasAccess(rootUriOrPath);
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'hasAccess',
        <String, dynamic>{'treeUri': rootUriOrPath},
      );
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> subdirectoryExists(String rootUriOrPath, String name) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.subdirectoryExists(rootUriOrPath, name);
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'subdirectoryExists',
        <String, dynamic>{'treeUri': rootUriOrPath, 'name': name},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<String> ensureSubdirectory(String rootUriOrPath, String name) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.ensureSubdirectory(rootUriOrPath, name);
    }
    try {
      final result = await _channel.invokeMethod<String>(
        'ensureSubdirectory',
        <String, dynamic>{'treeUri': rootUriOrPath, 'name': name},
      );
      return result ?? name;
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<bool> renameSubdirectory(
    String rootUriOrPath,
    String oldName,
    String newName,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.renameSubdirectory(rootUriOrPath, oldName, newName);
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'renameSubdirectory',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'oldName': oldName,
          'newName': newName,
        },
      );
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> writeStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    String content,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.writeStringFile(rootUriOrPath, relativeSegments, content);
    }
    try {
      await _channel.invokeMethod<void>(
        'writeStringFile',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeSegments,
          'content': content,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<void> writeBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  }) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.writeBytesFile(
        rootUriOrPath,
        relativeSegments,
        bytes,
        mimeType: mimeType,
      );
    }
    try {
      await _channel.invokeMethod<void>(
        'writeBytesFile',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeSegments,
          'bytes': bytes,
          'mimeType': mimeType,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<String?> readStringFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.readStringFile(rootUriOrPath, relativeSegments);
    }
    try {
      return await _channel.invokeMethod<String>(
        'readStringFile',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeSegments,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<Uint8List?> readBytesFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.readBytesFile(rootUriOrPath, relativeSegments);
    }
    try {
      return await _channel.invokeMethod<Uint8List>(
        'readBytesFile',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeSegments,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<List<String>> listFileNames(
    String rootUriOrPath,
    List<String> relativeDirSegments,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.listFileNames(rootUriOrPath, relativeDirSegments);
    }
    try {
      final list = await _channel.invokeListMethod<String>(
        'listFileNames',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeDirSegments,
        },
      );
      final names = list ?? <String>[];
      names.sort();
      return names;
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<void> deleteFile(
    String rootUriOrPath,
    List<String> relativeSegments,
  ) async {
    if (!_useSaf(rootUriOrPath)) {
      return _local.deleteFile(rootUriOrPath, relativeSegments);
    }
    try {
      await _channel.invokeMethod<void>(
        'deleteFile',
        <String, dynamic>{
          'treeUri': rootUriOrPath,
          'segments': relativeSegments,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  static ProjectStorageException _mapPlatformError(PlatformException e) {
    switch (e.code) {
      case 'PERMISSION_DENIED':
        return ProjectStorageException(
          ProjectStorageErrorCode.permissionDenied,
          e.message ??
              'Storage access was revoked. Re-select the folder in Settings.',
        );
      case 'NOT_FOUND':
        return ProjectStorageException(
          ProjectStorageErrorCode.folderNotFound,
          e.message ??
              'The selected folder could not be found. It may have been moved or deleted.',
        );
      default:
        return ProjectStorageException(
          ProjectStorageErrorCode.ioError,
          e.message ?? 'Storage error while accessing folder.',
        );
    }
  }
}
