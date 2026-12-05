import 'dart:convert';
import 'dart:math';

enum McpPermissionScope {
  appSettings,
  novels,
  chapters,
  characters,
  world,
  planning,
  destructive;

  String label(bool isIndo) {
    switch (this) {
      case McpPermissionScope.appSettings:
        return isIndo ? 'Pengaturan Aplikasi' : 'App Settings';
      case McpPermissionScope.novels:
        return isIndo ? 'Novel & Metadata' : 'Novels & Metadata';
      case McpPermissionScope.chapters:
        return isIndo ? 'Bab & Naskah' : 'Chapters & Manuscript';
      case McpPermissionScope.characters:
        return isIndo ? 'Karakter' : 'Characters';
      case McpPermissionScope.world:
        return isIndo ? 'Dunia & Lore' : 'World & Lore';
      case McpPermissionScope.planning:
        return isIndo ? 'Linimasa & Adegan' : 'Timeline & Scenes';
      case McpPermissionScope.destructive:
        return isIndo ? 'Hapus Data' : 'Allow Deletions';
    }
  }

  String description(bool isIndo) {
    switch (this) {
      case McpPermissionScope.appSettings:
        return isIndo
            ? 'Ubah tema, warna aksen, ukuran dan jenis huruf editor, serta bahasa'
            : 'Change theme mode, accent color, editor font size, typeface, and language';
      case McpPermissionScope.novels:
        return isIndo
            ? 'Buat dan perbarui judul, sinopsis, genre, status, dan target kata novel'
            : 'Create and update novel titles, synopses, genres, status, and word targets';
      case McpPermissionScope.chapters:
        return isIndo
            ? 'Buat bab baru dan perbarui teks naskah serta ringkasan bab'
            : 'Create chapters and edit manuscript text and chapter summaries';
      case McpPermissionScope.characters:
        return isIndo
            ? 'Buat dan perbarui profil karakter, peran, dan latar belakang'
            : 'Create and update character profiles, roles, and backstories';
      case McpPermissionScope.world:
        return isIndo
            ? 'Buat dan perbarui entri dunia, kategori, dan status kanon'
            : 'Create and update world lore entries and canon status';
      case McpPermissionScope.planning:
        return isIndo
            ? 'Buat peristiwa linimasa dan kartu adegan untuk kerangka cerita'
            : 'Create timeline events and scene cards for story outlines';
      case McpPermissionScope.destructive:
        return isIndo
            ? 'Izinkan agen menghapus novel, bab, karakter, lore, atau kerangka'
            : 'Allow agents to delete novels, chapters, characters, lore, or outline items';
    }
  }

  static McpPermissionScope? fromName(String value) {
    for (final scope in McpPermissionScope.values) {
      if (scope.name == value) return scope;
    }
    return null;
  }
}

class McpConfig {
  static const int defaultPort = 3847;
  static const int minPort = 1024;
  static const int maxPort = 65535;

  static const Set<McpPermissionScope> defaultScopes = {
    McpPermissionScope.appSettings,
    McpPermissionScope.novels,
    McpPermissionScope.chapters,
    McpPermissionScope.characters,
    McpPermissionScope.world,
    McpPermissionScope.planning,
  };

  final int port;
  final bool allowLan;
  final String authToken;
  final Set<McpPermissionScope> allowedScopes;

  const McpConfig({
    this.port = defaultPort,
    this.allowLan = false,
    required this.authToken,
    this.allowedScopes = defaultScopes,
  });

  bool get allowAll => McpPermissionScope.values.every(allowedScopes.contains);

  bool get isReadOnly => allowedScopes.isEmpty;

  bool isAllowed(McpPermissionScope scope) => allowedScopes.contains(scope);

  String endpointUrl({String? hostOverride}) {
    final host = (hostOverride != null && hostOverride.trim().isNotEmpty)
        ? hostOverride.trim()
        : '127.0.0.1';
    return 'http://$host:$port/mcp';
  }

  String toClientConfigJson({String? hostOverride}) {
    final payload = <String, Object>{
      'mcpServers': <String, Object>{
        'novellie': <String, Object>{
          'url': endpointUrl(hostOverride: hostOverride),
          'headers': <String, String>{
            'Authorization': 'Bearer $authToken',
          },
        },
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  McpConfig copyWith({
    int? port,
    bool? allowLan,
    String? authToken,
    Set<McpPermissionScope>? allowedScopes,
  }) {
    return McpConfig(
      port: port ?? this.port,
      allowLan: allowLan ?? this.allowLan,
      authToken: authToken ?? this.authToken,
      allowedScopes: allowedScopes ?? this.allowedScopes,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'port': port,
      'allowLan': allowLan,
      'authToken': authToken,
      'allowedScopes': allowedScopes.map((s) => s.name).toList()..sort(),
    };
  }

  factory McpConfig.fromJson(Map<String, dynamic> json) {
    final rawPort = json['port'];
    final parsedPort = rawPort is int && rawPort >= minPort && rawPort <= maxPort
        ? rawPort
        : defaultPort;

    final rawAllowLan = json['allowLan'];
    final allowLan = rawAllowLan is bool ? rawAllowLan : false;

    final rawToken = json['authToken'];
    final token =
        rawToken is String && rawToken.trim().isNotEmpty
            ? rawToken.trim()
            : generateToken();

    final rawScopes = json['allowedScopes'];
    Set<McpPermissionScope> scopes = defaultScopes;
    if (rawScopes is List<dynamic>) {
      scopes = <McpPermissionScope>{};
      for (final item in rawScopes) {
        if (item is String) {
          final parsed = McpPermissionScope.fromName(item);
          if (parsed != null) {
            scopes.add(parsed);
          }
        }
      }
    }

    return McpConfig(
      port: parsedPort,
      allowLan: allowLan,
      authToken: token,
      allowedScopes: Set<McpPermissionScope>.unmodifiable(scopes),
    );
  }

  static String generateToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
