import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/mcp_config_model.dart';

class McpToolException implements Exception {
  final int code;
  final String message;

  const McpToolException(this.code, this.message);

  @override
  String toString() => 'McpToolException($code): $message';
}

abstract class McpToolHandler {
  Future<Map<String, dynamic>> listNovels();
  Future<Map<String, dynamic>> getNovel(String novelId);
  Future<Map<String, dynamic>> createNovel(Map<String, dynamic> args);
  Future<Map<String, dynamic>> updateNovel(Map<String, dynamic> args);

  Future<Map<String, dynamic>> listChapters(String novelId);
  Future<Map<String, dynamic>> getChapter(String chapterId);
  Future<Map<String, dynamic>> createChapter(Map<String, dynamic> args);
  Future<Map<String, dynamic>> updateChapterContent(Map<String, dynamic> args);

  Future<Map<String, dynamic>> listCharacters(String novelId);
  Future<Map<String, dynamic>> getCharacter(String characterId);
  Future<Map<String, dynamic>> createCharacter(Map<String, dynamic> args);
  Future<Map<String, dynamic>> updateCharacter(Map<String, dynamic> args);

  Future<Map<String, dynamic>> listWorldEntries(String novelId);
  Future<Map<String, dynamic>> createWorldEntry(Map<String, dynamic> args);
  Future<Map<String, dynamic>> updateWorldEntry(Map<String, dynamic> args);

  Future<Map<String, dynamic>> listPlanning(String novelId);
  Future<Map<String, dynamic>> createTimelineEvent(Map<String, dynamic> args);
  Future<Map<String, dynamic>> createSceneCard(Map<String, dynamic> args);

  Future<Map<String, dynamic>> getAppSettings();
  Future<Map<String, dynamic>> updateAppSettings(Map<String, dynamic> args);

  Future<Map<String, dynamic>> deleteItem(String type, String id);
}

class _ToolSpec {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  final Set<McpPermissionScope> requiredScopes;

  const _ToolSpec({
    required this.name,
    required this.description,
    required this.inputSchema,
    this.requiredScopes = const {},
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'description': description,
      'inputSchema': inputSchema,
    };
  }
}

class McpServerService {
  static const String protocolVersion = '2025-03-26';
  static const String serverName = 'novellie';
  static const String serverVersion = '1.0.0';
  static const int _maxBodyBytes = 2 * 1024 * 1024;

  static const int errParse = -32700;
  static const int errInvalidRequest = -32600;
  static const int errMethodNotFound = -32601;
  static const int errInvalidParams = -32602;
  static const int errInternal = -32603;
  static const int errPermissionDenied = -32001;

  final McpToolHandler _handler;
  final void Function(String method)? onRequest;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _subscription;
  McpConfig _config;
  String _sessionId = McpConfig.generateToken();

  McpServerService({
    required McpToolHandler handler,
    required McpConfig initialConfig,
    this.onRequest,
  }) : _handler = handler,
       _config = initialConfig;

  bool get isRunning => _server != null;
  int? get boundPort => _server?.port;
  String? get boundAddress => _server?.address.address;

  void updateConfig(McpConfig config) {
    _config = config;
  }

  Future<int> start(McpConfig config) async {
    if (config.port != 0 &&
        (config.port < McpConfig.minPort || config.port > McpConfig.maxPort)) {
      throw ArgumentError(
        'Port must be between ${McpConfig.minPort} and ${McpConfig.maxPort}.',
      );
    }

    await stop();
    _config = config;
    _sessionId = McpConfig.generateToken();

    final address =
        config.allowLan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4;
    final server = await HttpServer.bind(address, config.port);
    _server = server;
    _subscription = server.listen(
      _handleHttpRequest,
      onError: (_) {},
      cancelOnError: false,
    );
    return server.port;
  }

  Future<void> stop() async {
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      await sub.cancel();
    }
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  static Future<String> resolveDisplayHost({required bool allowLan}) async {
    if (!allowLan) return '127.0.0.1';
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.isLinkLocal) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return '127.0.0.1';
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final response = request.response;
    _applyCorsHeaders(response);

    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      return;
    }

    if (!_isAuthorized(request)) {
      await _sendJson(
        response,
        HttpStatus.unauthorized,
        <String, dynamic>{
          'jsonrpc': '2.0',
          'error': <String, dynamic>{
            'code': errPermissionDenied,
            'message': 'Unauthorized: valid Bearer token required.',
          },
        },
      );
      return;
    }

    final path = request.uri.path;
    if (request.method == 'GET' && path == '/health') {
      await _sendJson(
        response,
        HttpStatus.ok,
        <String, dynamic>{
          'status': 'ok',
          'server': serverName,
          'version': serverVersion,
          'protocolVersion': protocolVersion,
        },
      );
      return;
    }

    if (path != '/mcp' && path != '/') {
      await _sendJson(
        response,
        HttpStatus.notFound,
        <String, dynamic>{
          'error': 'Not found. Use POST /mcp for MCP requests.',
        },
      );
      return;
    }

    if (request.method == 'DELETE') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      return;
    }

    if (request.method == 'GET') {
      final accept = request.headers.value(HttpHeaders.acceptHeader) ?? '';
      // Per MCP Streamable HTTP spec, return 405 if client asks for server-push SSE stream.
      if (accept.contains('text/event-stream')) {
        response.statusCode = HttpStatus.methodNotAllowed;
        await response.close();
        return;
      }
      await _sendJson(
        response,
        HttpStatus.ok,
        <String, dynamic>{
          'server': serverName,
          'version': serverVersion,
          'transport': 'streamable-http',
          'protocolVersion': protocolVersion,
        },
      );
      return;
    }

    if (request.method != 'POST') {
      response.statusCode = HttpStatus.methodNotAllowed;
      await response.close();
      return;
    }

    final String bodyText;
    try {
      bodyText = await _readBody(request);
    } on _PayloadTooLargeException {
      await _sendJson(
        response,
        HttpStatus.requestEntityTooLarge,
        _jsonRpcError(null, errInvalidRequest, 'Request body exceeds 2 MB limit.'),
      );
      return;
    } catch (_) {
      await _sendJson(
        response,
        HttpStatus.badRequest,
        _jsonRpcError(null, errParse, 'Unable to read UTF-8 request body.'),
      );
      return;
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(bodyText);
    } catch (_) {
      await _sendJson(
        response,
        HttpStatus.badRequest,
        _jsonRpcError(null, errParse, 'Parse error: invalid JSON.'),
      );
      return;
    }

    response.headers.set('Mcp-Session-Id', _sessionId);

    if (decoded is List<dynamic>) {
      if (decoded.isEmpty) {
        await _sendJson(
          response,
          HttpStatus.badRequest,
          _jsonRpcError(null, errInvalidRequest, 'Empty JSON-RPC batch.'),
        );
        return;
      }
      final responses = <Map<String, dynamic>>[];
      for (final entry in decoded) {
        final result = await _dispatchJsonRpc(entry);
        if (result != null) {
          responses.add(result);
        }
      }
      if (responses.isEmpty) {
        response.statusCode = HttpStatus.accepted;
        await response.close();
        return;
      }
      await _sendJson(response, HttpStatus.ok, responses);
      return;
    }

    final result = await _dispatchJsonRpc(decoded);
    if (result == null) {
      response.statusCode = HttpStatus.accepted;
      await response.close();
      return;
    }
    await _sendJson(response, HttpStatus.ok, result);
  }

  Future<Map<String, dynamic>?> _dispatchJsonRpc(Object? raw) async {
    if (raw is! Map<String, dynamic>) {
      return _jsonRpcError(null, errInvalidRequest, 'Invalid JSON-RPC request.');
    }

    final id = raw['id'];
    final hasId = raw.containsKey('id');
    final version = raw['jsonrpc'];
    final method = raw['method'];

    if (version != '2.0' || method is! String || method.isEmpty) {
      return _jsonRpcError(
        hasId ? id : null,
        errInvalidRequest,
        'Request must include jsonrpc "2.0" and a string method.',
      );
    }

    onRequest?.call(method);

    // JSON-RPC notifications omit id and expect no response payload.
    if (!hasId || method.startsWith('notifications/')) {
      return null;
    }

    final rawParams = raw['params'];
    final params = rawParams is Map<String, dynamic>
        ? rawParams
        : const <String, dynamic>{};

    try {
      switch (method) {
        case 'initialize':
          return _jsonRpcResult(id, <String, dynamic>{
            'protocolVersion': protocolVersion,
            'capabilities': <String, dynamic>{
              'tools': <String, dynamic>{'listChanged': false},
              'resources': <String, dynamic>{'listChanged': false},
            },
            'serverInfo': <String, dynamic>{
              'name': serverName,
              'version': serverVersion,
            },
            'instructions':
                'Novellie MCP server. Read tools are available for novels, chapters, characters, world lore, planning, and app settings. Write and delete tools require the matching permission scope in Novellie MCP Connect settings.',
          });

        case 'ping':
          return _jsonRpcResult(id, const <String, dynamic>{});

        case 'tools/list':
          return _jsonRpcResult(id, <String, dynamic>{
            'tools': _availableTools().map((t) => t.toJson()).toList(),
          });

        case 'tools/call':
          return await _handleToolCall(id, params);

        case 'resources/list':
          return _jsonRpcResult(id, <String, dynamic>{
            'resources': <Map<String, dynamic>>[
              <String, dynamic>{
                'uri': 'novellie://novels',
                'name': 'Novels Library',
                'description': 'All active novels stored in Novellie.',
                'mimeType': 'application/json',
              },
              <String, dynamic>{
                'uri': 'novellie://settings',
                'name': 'App Settings',
                'description':
                    'Current Novellie theme, typography, and language settings.',
                'mimeType': 'application/json',
              },
            ],
          });

        case 'resources/read':
          return await _handleResourceRead(id, params);

        default:
          return _jsonRpcError(
            id,
            errMethodNotFound,
            'Method not found: $method',
          );
      }
    } on McpToolException catch (e) {
      return _jsonRpcError(id, e.code, e.message);
    } catch (e) {
      return _jsonRpcError(id, errInternal, 'Internal error: $e');
    }
  }

  Future<Map<String, dynamic>> _handleToolCall(
    Object? id,
    Map<String, dynamic> params,
  ) async {
    final name = params['name'];
    if (name is! String || name.isEmpty) {
      return _jsonRpcError(id, errInvalidParams, 'Missing tool name.');
    }

    final rawArgs = params['arguments'];
    final args = rawArgs is Map<String, dynamic>
        ? rawArgs
        : const <String, dynamic>{};

    final spec = _findToolSpec(name);
    if (spec == null) {
      return _jsonRpcError(id, errMethodNotFound, 'Unknown tool: $name');
    }

    for (final scope in spec.requiredScopes) {
      if (!_config.isAllowed(scope)) {
        return _jsonRpcError(
          id,
          errPermissionDenied,
          'Permission denied: enable "${scope.label(false)}" in Novellie MCP Connect settings.',
        );
      }
    }

    if (name == 'delete_item') {
      final type = _requireString(args, 'type');
      final entityScope = _scopeForDeleteType(type);
      if (entityScope == null) {
        return _jsonRpcError(
          id,
          errInvalidParams,
          'Invalid delete type "$type".',
        );
      }
      if (!_config.isAllowed(entityScope)) {
        return _jsonRpcError(
          id,
          errPermissionDenied,
          'Permission denied: enable "${entityScope.label(false)}" and "${McpPermissionScope.destructive.label(false)}" in Novellie MCP Connect settings.',
        );
      }
    }

    final Map<String, dynamic> data;
    switch (name) {
      case 'list_novels':
        data = await _handler.listNovels();
        break;
      case 'get_novel':
        data = await _handler.getNovel(_requireString(args, 'novelId'));
        break;
      case 'create_novel':
        data = await _handler.createNovel(args);
        break;
      case 'update_novel':
        data = await _handler.updateNovel(args);
        break;
      case 'list_chapters':
        data = await _handler.listChapters(_requireString(args, 'novelId'));
        break;
      case 'get_chapter':
        data = await _handler.getChapter(_requireString(args, 'chapterId'));
        break;
      case 'create_chapter':
        data = await _handler.createChapter(args);
        break;
      case 'update_chapter_content':
        data = await _handler.updateChapterContent(args);
        break;
      case 'list_characters':
        data = await _handler.listCharacters(_requireString(args, 'novelId'));
        break;
      case 'get_character':
        data = await _handler.getCharacter(_requireString(args, 'characterId'));
        break;
      case 'create_character':
        data = await _handler.createCharacter(args);
        break;
      case 'update_character':
        data = await _handler.updateCharacter(args);
        break;
      case 'list_world_entries':
        data = await _handler.listWorldEntries(_requireString(args, 'novelId'));
        break;
      case 'create_world_entry':
        data = await _handler.createWorldEntry(args);
        break;
      case 'update_world_entry':
        data = await _handler.updateWorldEntry(args);
        break;
      case 'list_planning':
        data = await _handler.listPlanning(_requireString(args, 'novelId'));
        break;
      case 'create_timeline_event':
        data = await _handler.createTimelineEvent(args);
        break;
      case 'create_scene_card':
        data = await _handler.createSceneCard(args);
        break;
      case 'get_app_settings':
        data = await _handler.getAppSettings();
        break;
      case 'update_app_settings':
        data = await _handler.updateAppSettings(args);
        break;
      case 'delete_item':
        data = await _handler.deleteItem(
          _requireString(args, 'type'),
          _requireString(args, 'id'),
        );
        break;
      default:
        return _jsonRpcError(id, errMethodNotFound, 'Unknown tool: $name');
    }

    return _jsonRpcResult(id, <String, dynamic>{
      'content': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'text',
          'text': const JsonEncoder.withIndent('  ').convert(data),
        },
      ],
      'isError': false,
    });
  }

  Future<Map<String, dynamic>> _handleResourceRead(
    Object? id,
    Map<String, dynamic> params,
  ) async {
    final uri = params['uri'];
    if (uri is! String || uri.isEmpty) {
      return _jsonRpcError(id, errInvalidParams, 'Missing resource uri.');
    }

    Map<String, dynamic> payload;
    if (uri == 'novellie://novels') {
      payload = await _handler.listNovels();
    } else if (uri == 'novellie://settings') {
      payload = await _handler.getAppSettings();
    } else if (uri.startsWith('novellie://novels/')) {
      final novelId = uri.substring('novellie://novels/'.length);
      if (novelId.isEmpty) {
        return _jsonRpcError(id, errInvalidParams, 'Missing novelId in uri.');
      }
      payload = await _handler.getNovel(novelId);
    } else {
      return _jsonRpcError(id, errInvalidParams, 'Unknown resource uri: $uri');
    }

    return _jsonRpcResult(id, <String, dynamic>{
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{
          'uri': uri,
          'mimeType': 'application/json',
          'text': const JsonEncoder.withIndent('  ').convert(payload),
        },
      ],
    });
  }

  McpPermissionScope? _scopeForDeleteType(String type) {
    switch (type) {
      case 'novel':
        return McpPermissionScope.novels;
      case 'chapter':
        return McpPermissionScope.chapters;
      case 'character':
        return McpPermissionScope.characters;
      case 'world_entry':
        return McpPermissionScope.world;
      case 'timeline_event':
      case 'scene_card':
        return McpPermissionScope.planning;
      default:
        return null;
    }
  }

  String _requireString(Map<String, dynamic> args, String key) {
    final value = args[key];
    if (value is! String || value.trim().isEmpty) {
      throw McpToolException(
        errInvalidParams,
        'Parameter "$key" must be a non-empty string.',
      );
    }
    return value.trim();
  }

  List<_ToolSpec> _availableTools() {
    return _allToolSpecs.where((spec) {
      for (final scope in spec.requiredScopes) {
        if (!_config.isAllowed(scope)) return false;
      }
      return true;
    }).toList();
  }

  _ToolSpec? _findToolSpec(String name) {
    for (final spec in _allToolSpecs) {
      if (spec.name == name) return spec;
    }
    return null;
  }

  bool _isAuthorized(HttpRequest request) {
    final header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header == null || !header.startsWith('Bearer ')) {
      return false;
    }
    final supplied = header.substring('Bearer '.length).trim();
    return _constantTimeEquals(supplied, _config.authToken);
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  Future<String> _readBody(HttpRequest request) async {
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in request) {
      if (buffer.length + chunk.length > _maxBodyBytes) {
        throw const _PayloadTooLargeException();
      }
      buffer.add(chunk);
    }
    return utf8.decode(buffer.takeBytes());
  }

  void _applyCorsHeaders(HttpResponse response) {
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set(
      'Access-Control-Allow-Methods',
      'GET, POST, DELETE, OPTIONS',
    );
    response.headers.set(
      'Access-Control-Allow-Headers',
      'Content-Type, Authorization, Mcp-Session-Id, Accept',
    );
    response.headers.set('Access-Control-Expose-Headers', 'Mcp-Session-Id');
  }

  Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Object payload,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(payload));
    await response.close();
  }

  Map<String, dynamic> _jsonRpcResult(Object? id, Map<String, dynamic> result) {
    return <String, dynamic>{
      'jsonrpc': '2.0',
      'id': id,
      'result': result,
    };
  }

  Map<String, dynamic> _jsonRpcError(Object? id, int code, String message) {
    return <String, dynamic>{
      'jsonrpc': '2.0',
      'id': id,
      'error': <String, dynamic>{
        'code': code,
        'message': message,
      },
    };
  }

  static const List<_ToolSpec> _allToolSpecs = <_ToolSpec>[
    _ToolSpec(
      name: 'list_novels',
      description: 'List all novels in the Novellie library.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{},
      },
    ),
    _ToolSpec(
      name: 'get_novel',
      description: 'Get details for a single novel by ID.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'create_novel',
      description: 'Create a new novel in Novellie.',
      requiredScopes: {McpPermissionScope.novels},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'title': <String, dynamic>{'type': 'string'},
          'subtitle': <String, dynamic>{'type': 'string'},
          'author': <String, dynamic>{'type': 'string'},
          'description': <String, dynamic>{'type': 'string'},
          'genre': <String, dynamic>{'type': 'string'},
          'status': <String, dynamic>{
            'type': 'string',
            'enum': <String>[
              'idea',
              'planning',
              'drafting',
              'revising',
              'completed',
              'onHold',
            ],
          },
          'novelWordTarget': <String, dynamic>{'type': 'integer'},
          'chapterWordTarget': <String, dynamic>{'type': 'integer'},
        },
        'required': <String>['title'],
      },
    ),
    _ToolSpec(
      name: 'update_novel',
      description: 'Update metadata of an existing novel.',
      requiredScopes: {McpPermissionScope.novels},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'title': <String, dynamic>{'type': 'string'},
          'subtitle': <String, dynamic>{'type': 'string'},
          'author': <String, dynamic>{'type': 'string'},
          'description': <String, dynamic>{'type': 'string'},
          'genre': <String, dynamic>{'type': 'string'},
          'status': <String, dynamic>{'type': 'string'},
          'novelWordTarget': <String, dynamic>{'type': 'integer'},
          'chapterWordTarget': <String, dynamic>{'type': 'integer'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'list_chapters',
      description: 'List chapters belonging to a novel.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'get_chapter',
      description: 'Get chapter metadata and plain text manuscript content.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'chapterId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['chapterId'],
      },
    ),
    _ToolSpec(
      name: 'create_chapter',
      description: 'Create a new chapter in a novel.',
      requiredScopes: {McpPermissionScope.chapters},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'title': <String, dynamic>{'type': 'string'},
          'arcId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'update_chapter_content',
      description: 'Update a chapter title, summary, status, or manuscript text.',
      requiredScopes: {McpPermissionScope.chapters},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'chapterId': <String, dynamic>{'type': 'string'},
          'plainText': <String, dynamic>{'type': 'string'},
          'title': <String, dynamic>{'type': 'string'},
          'summary': <String, dynamic>{'type': 'string'},
          'status': <String, dynamic>{
            'type': 'string',
            'enum': <String>[
              'planned',
              'drafting',
              'drafted',
              'revised',
              'complete',
            ],
          },
        },
        'required': <String>['chapterId'],
      },
    ),
    _ToolSpec(
      name: 'list_characters',
      description: 'List characters belonging to a novel.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'get_character',
      description: 'Get a character profile by ID.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'characterId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['characterId'],
      },
    ),
    _ToolSpec(
      name: 'create_character',
      description: 'Create a character in a novel.',
      requiredScopes: {McpPermissionScope.characters},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'name': <String, dynamic>{'type': 'string'},
          'nickname': <String, dynamic>{'type': 'string'},
          'role': <String, dynamic>{'type': 'string'},
          'ageText': <String, dynamic>{'type': 'string'},
          'gender': <String, dynamic>{'type': 'string'},
          'race': <String, dynamic>{'type': 'string'},
          'appearance': <String, dynamic>{'type': 'string'},
          'goal': <String, dynamic>{'type': 'string'},
          'flaw': <String, dynamic>{'type': 'string'},
          'fear': <String, dynamic>{'type': 'string'},
          'secret': <String, dynamic>{'type': 'string'},
          'backstory': <String, dynamic>{'type': 'string'},
          'notes': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId', 'name'],
      },
    ),
    _ToolSpec(
      name: 'update_character',
      description: 'Update an existing character profile.',
      requiredScopes: {McpPermissionScope.characters},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'characterId': <String, dynamic>{'type': 'string'},
          'name': <String, dynamic>{'type': 'string'},
          'nickname': <String, dynamic>{'type': 'string'},
          'role': <String, dynamic>{'type': 'string'},
          'ageText': <String, dynamic>{'type': 'string'},
          'gender': <String, dynamic>{'type': 'string'},
          'race': <String, dynamic>{'type': 'string'},
          'appearance': <String, dynamic>{'type': 'string'},
          'personality': <String, dynamic>{'type': 'string'},
          'motivation': <String, dynamic>{'type': 'string'},
          'goal': <String, dynamic>{'type': 'string'},
          'flaw': <String, dynamic>{'type': 'string'},
          'fear': <String, dynamic>{'type': 'string'},
          'secret': <String, dynamic>{'type': 'string'},
          'backstory': <String, dynamic>{'type': 'string'},
          'notes': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['characterId'],
      },
    ),
    _ToolSpec(
      name: 'list_world_entries',
      description: 'List world categories and lore entries for a novel.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'create_world_entry',
      description: 'Create a world lore entry in a category.',
      requiredScopes: {McpPermissionScope.world},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'categoryId': <String, dynamic>{'type': 'string'},
          'name': <String, dynamic>{'type': 'string'},
          'subtitle': <String, dynamic>{'type': 'string'},
          'summary': <String, dynamic>{'type': 'string'},
          'verifiedCanon': <String, dynamic>{'type': 'boolean'},
        },
        'required': <String>['novelId', 'categoryId', 'name'],
      },
    ),
    _ToolSpec(
      name: 'update_world_entry',
      description: 'Update an existing world lore entry.',
      requiredScopes: {McpPermissionScope.world},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'entryId': <String, dynamic>{'type': 'string'},
          'name': <String, dynamic>{'type': 'string'},
          'subtitle': <String, dynamic>{'type': 'string'},
          'summary': <String, dynamic>{'type': 'string'},
          'verifiedCanon': <String, dynamic>{'type': 'boolean'},
        },
        'required': <String>['entryId'],
      },
    ),
    _ToolSpec(
      name: 'list_planning',
      description: 'List timeline events and scene cards for a novel.',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId'],
      },
    ),
    _ToolSpec(
      name: 'create_timeline_event',
      description: 'Create a timeline event for a novel.',
      requiredScopes: {McpPermissionScope.planning},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'title': <String, dynamic>{'type': 'string'},
          'description': <String, dynamic>{'type': 'string'},
          'dateText': <String, dynamic>{'type': 'string'},
          'sortKey': <String, dynamic>{'type': 'number'},
          'notes': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId', 'title'],
      },
    ),
    _ToolSpec(
      name: 'create_scene_card',
      description: 'Create a scene card for a novel outline.',
      requiredScopes: {McpPermissionScope.planning},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'novelId': <String, dynamic>{'type': 'string'},
          'chapterId': <String, dynamic>{'type': 'string'},
          'title': <String, dynamic>{'type': 'string'},
          'purpose': <String, dynamic>{'type': 'string'},
          'dramaticQuestion': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['novelId', 'title'],
      },
    ),
    _ToolSpec(
      name: 'get_app_settings',
      description:
          'Read current Novellie app settings (theme, accent color, editor typography, language).',
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{},
      },
    ),
    _ToolSpec(
      name: 'update_app_settings',
      description:
          'Update Novellie app settings (themeMode, themeColor, editorFontSize, editorFontFamily, language).',
      requiredScopes: {McpPermissionScope.appSettings},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'themeMode': <String, dynamic>{
            'type': 'string',
            'enum': <String>['system', 'light', 'dark'],
          },
          'themeColor': <String, dynamic>{
            'type': 'string',
            'enum': <String>['ocean', 'purple', 'green', 'red', 'amber', 'teal'],
          },
          'editorFontSize': <String, dynamic>{
            'type': 'number',
            'minimum': 12,
            'maximum': 28,
          },
          'editorFontFamily': <String, dynamic>{
            'type': 'string',
            'enum': <String>['Signika', 'Serif', 'Sans-Serif', 'Monospace'],
          },
          'language': <String, dynamic>{
            'type': 'string',
            'enum': <String>['system', 'en', 'id'],
          },
        },
      },
    ),
    _ToolSpec(
      name: 'delete_item',
      description:
          'Delete an item by type and ID (requires Allow Deletions and the matching entity scope).',
      requiredScopes: {McpPermissionScope.destructive},
      inputSchema: <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'type': <String, dynamic>{
            'type': 'string',
            'enum': <String>[
              'novel',
              'chapter',
              'character',
              'world_entry',
              'timeline_event',
              'scene_card',
            ],
          },
          'id': <String, dynamic>{'type': 'string'},
        },
        'required': <String>['type', 'id'],
      },
    ),
  ];
}

class _PayloadTooLargeException implements Exception {
  const _PayloadTooLargeException();
}
