class ProjectFilenameSanitizer {
  static final RegExp _illegalChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');
  static final RegExp _multiWhitespaceOrUnderscore = RegExp(r'[\s_]+');
  static final RegExp _leadingOrTrailingDots = RegExp(r'^\.+|\.+$');
  static const int maxLength = 80;

  static const Set<String> _reservedNames = <String>{
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };

  /// Converts a novel title into a safe cross-platform folder name.
  static String sanitizeFolderName(String rawTitle, {String? fallbackId}) {
    var cleaned = rawTitle.replaceAll(_illegalChars, '_').trim();
    cleaned = cleaned.replaceAll(_leadingOrTrailingDots, '').trim();
    cleaned = cleaned.replaceAll(_multiWhitespaceOrUnderscore, '_');
    cleaned = cleaned.replaceAll(RegExp(r'^_+|_+$'), '');

    if (cleaned.isEmpty) {
      final suffix = _shortSuffix(fallbackId);
      return suffix.isEmpty ? 'Untitled_Novel' : 'Untitled_Novel_$suffix';
    }

    if (_reservedNames.contains(cleaned.toUpperCase())) {
      cleaned = 'novel_$cleaned';
    }

    if (cleaned.length > maxLength) {
      cleaned = cleaned.substring(0, maxLength).replaceAll(RegExp(r'[._]+$'), '');
      if (cleaned.isEmpty) {
        return 'Untitled_Novel';
      }
    }

    return cleaned;
  }

  /// Sanitizes an entity ID for safe use in JSON file names like chapter_<id>.json.
  static String sanitizeFileSegment(String rawId) {
    final cleaned = rawId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_').trim();
    return cleaned.isEmpty ? 'item' : cleaned;
  }

  static String disambiguateFolderName(String baseName, String novelId) {
    final suffix = _shortSuffix(novelId);
    if (suffix.isEmpty) return '${baseName}_copy';
    final maxBase = maxLength - suffix.length - 1;
    final clipped = baseName.length > maxBase
        ? baseName.substring(0, maxBase).replaceAll(RegExp(r'[._]+$'), '')
        : baseName;
    return '${clipped}_$suffix';
  }

  static String _shortSuffix(String? id) {
    if (id == null || id.trim().isEmpty) return '';
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (clean.isEmpty) return '';
    return clean.length <= 6 ? clean : clean.substring(0, 6);
  }
}
