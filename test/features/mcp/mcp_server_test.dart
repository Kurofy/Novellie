import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novellie/core/theme/theme.dart';
import 'package:novellie/features/mcp/application/mcp_providers.dart';
import 'package:novellie/features/mcp/data/services/mcp_server_service.dart';
import 'package:novellie/features/mcp/domain/models/mcp_config_model.dart';
import 'package:novellie/features/mcp/presentation/screens/mcp_connect_screen.dart';
import 'package:novellie/features/settings/application/settings_providers.dart';
import 'package:novellie/features/settings/presentation/screens/settings_screen.dart';
import 'package:novellie/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMcpToolHandler implements McpToolHandler {
  Map<String, dynamic> settings = <String, dynamic>{
    'themeMode': 'system',
    'themeColor': 'ocean',
    'editorFontSize': 16.0,
    'editorFontFamily': 'Signika',
    'language': 'system',
  };

  final List<String> deletedItems = <String>[];

  @override
  Future<Map<String, dynamic>> listNovels() async => <String, dynamic>{
        'novels': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'n1', 'title': 'Starlight'},
        ],
      };

  @override
  Future<Map<String, dynamic>> getNovel(String novelId) async =>
      <String, dynamic>{'id': novelId, 'title': 'Starlight'};

  @override
  Future<Map<String, dynamic>> createNovel(Map<String, dynamic> args) async =>
      <String, dynamic>{'id': 'n2', 'title': args['title']};

  @override
  Future<Map<String, dynamic>> updateNovel(Map<String, dynamic> args) async =>
      args;

  @override
  Future<Map<String, dynamic>> listChapters(String novelId) async =>
      <String, dynamic>{'novelId': novelId, 'chapters': <Object>[]};

  @override
  Future<Map<String, dynamic>> getChapter(String chapterId) async =>
      <String, dynamic>{'id': chapterId, 'plainText': 'Hello'};

  @override
  Future<Map<String, dynamic>> createChapter(Map<String, dynamic> args) async =>
      <String, dynamic>{'id': 'c1', 'novelId': args['novelId']};

  @override
  Future<Map<String, dynamic>> updateChapterContent(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> listCharacters(String novelId) async =>
      <String, dynamic>{'novelId': novelId, 'characters': <Object>[]};

  @override
  Future<Map<String, dynamic>> getCharacter(String characterId) async =>
      <String, dynamic>{'id': characterId, 'name': 'Aria'};

  @override
  Future<Map<String, dynamic>> createCharacter(
    Map<String, dynamic> args,
  ) async =>
      <String, dynamic>{'id': 'ch1', 'name': args['name']};

  @override
  Future<Map<String, dynamic>> updateCharacter(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> listWorldEntries(String novelId) async =>
      <String, dynamic>{
        'novelId': novelId,
        'categories': <Object>[],
        'entries': <Object>[],
      };

  @override
  Future<Map<String, dynamic>> createWorldEntry(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> updateWorldEntry(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> listPlanning(String novelId) async =>
      <String, dynamic>{
        'novelId': novelId,
        'timelineEvents': <Object>[],
        'sceneCards': <Object>[],
      };

  @override
  Future<Map<String, dynamic>> createTimelineEvent(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> createSceneCard(
    Map<String, dynamic> args,
  ) async =>
      args;

  @override
  Future<Map<String, dynamic>> getAppSettings() async => settings;

  @override
  Future<Map<String, dynamic>> updateAppSettings(
    Map<String, dynamic> args,
  ) async {
    settings = <String, dynamic>{...settings, ...args};
    return settings;
  }

  @override
  Future<Map<String, dynamic>> deleteItem(String type, String id) async {
    deletedItems.add('$type:$id');
    return <String, dynamic>{'deleted': true, 'type': type, 'id': id};
  }
}

Future<({int statusCode, Map<String, dynamic> body, String? sessionId})>
    _postMcp({
  required int port,
  required Map<String, dynamic> payload,
  String? token,
}) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:$port/mcp'),
    );
    request.headers.contentType = ContentType.json;
    if (token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    request.write(jsonEncode(payload));
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    final decoded = jsonDecode(text) as Map<String, dynamic>;
    return (
      statusCode: response.statusCode,
      body: decoded,
      sessionId: response.headers.value('Mcp-Session-Id'),
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('McpConfig', () {
    test('serializes and builds valid client MCP JSON', () {
      const config = McpConfig(
        port: 4123,
        allowLan: false,
        authToken: 'abc123token',
        allowedScopes: {
          McpPermissionScope.appSettings,
          McpPermissionScope.novels,
        },
      );

      final restored = McpConfig.fromJson(config.toJson());
      expect(restored.port, 4123);
      expect(restored.allowLan, isFalse);
      expect(restored.authToken, 'abc123token');
      expect(restored.allowedScopes, config.allowedScopes);
      expect(restored.allowAll, isFalse);

      final jsonMap =
          jsonDecode(config.toClientConfigJson()) as Map<String, dynamic>;
      final servers = jsonMap['mcpServers'] as Map<String, dynamic>;
      final novellie = servers['novellie'] as Map<String, dynamic>;
      final headers = novellie['headers'] as Map<String, dynamic>;
      expect(novellie['url'], 'http://127.0.0.1:4123/mcp');
      expect(headers['Authorization'], 'Bearer abc123token');
    });
  });

  group('McpServerService HTTP JSON-RPC', () {
    late _FakeMcpToolHandler handler;
    late McpServerService service;
    late int port;
    const token = 'test-secret-token';

    setUp(() async {
      handler = _FakeMcpToolHandler();
      const initialConfig = McpConfig(
        port: 0,
        authToken: token,
        allowedScopes: {McpPermissionScope.novels},
      );
      service = McpServerService(
        handler: handler,
        initialConfig: initialConfig,
      );
      port = await service.start(initialConfig);
    });

    tearDown(() async {
      await service.stop();
    });

    test('rejects missing or invalid bearer token with 401', () async {
      final res = await _postMcp(
        port: port,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 1,
          'method': 'ping',
        },
      );
      expect(res.statusCode, HttpStatus.unauthorized);
    });

    test('handles initialize and enforces permission scopes on tools',
        () async {
      final initRes = await _postMcp(
        port: port,
        token: token,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 1,
          'method': 'initialize',
          'params': <String, dynamic>{},
        },
      );
      expect(initRes.statusCode, HttpStatus.ok);
      expect(initRes.sessionId, isNotEmpty);
      final initResult = initRes.body['result'] as Map<String, dynamic>;
      expect(initResult['protocolVersion'], McpServerService.protocolVersion);

      // appSettings scope is disabled -> update_app_settings must fail with -32001.
      final deniedRes = await _postMcp(
        port: port,
        token: token,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 2,
          'method': 'tools/call',
          'params': <String, dynamic>{
            'name': 'update_app_settings',
            'arguments': <String, dynamic>{'themeMode': 'dark'},
          },
        },
      );
      final deniedErr = deniedRes.body['error'] as Map<String, dynamic>;
      expect(deniedErr['code'], McpServerService.errPermissionDenied);

      // Enable appSettings live -> update_app_settings now succeeds.
      service.updateConfig(
        const McpConfig(
          port: 0,
          authToken: token,
          allowedScopes: {
            McpPermissionScope.novels,
            McpPermissionScope.appSettings,
          },
        ),
      );
      final okRes = await _postMcp(
        port: port,
        token: token,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 3,
          'method': 'tools/call',
          'params': <String, dynamic>{
            'name': 'update_app_settings',
            'arguments': <String, dynamic>{'themeMode': 'dark'},
          },
        },
      );
      expect(okRes.body['error'], isNull);
      expect(handler.settings['themeMode'], 'dark');

      // Destructive delete requires both destructive and target scope.
      final deleteDenied = await _postMcp(
        port: port,
        token: token,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 4,
          'method': 'tools/call',
          'params': <String, dynamic>{
            'name': 'delete_item',
            'arguments': <String, dynamic>{'type': 'novel', 'id': 'n1'},
          },
        },
      );
      expect(
        (deleteDenied.body['error'] as Map<String, dynamic>)['code'],
        McpServerService.errPermissionDenied,
      );

      service.updateConfig(
        McpConfig(
          port: 0,
          authToken: token,
          allowedScopes: Set<McpPermissionScope>.from(
            McpPermissionScope.values,
          ),
        ),
      );
      final deleteOk = await _postMcp(
        port: port,
        token: token,
        payload: <String, dynamic>{
          'jsonrpc': '2.0',
          'id': 5,
          'method': 'tools/call',
          'params': <String, dynamic>{
            'name': 'delete_item',
            'arguments': <String, dynamic>{'type': 'novel', 'id': 'n1'},
          },
        },
      );
      expect(deleteOk.body['error'], isNull);
      expect(handler.deletedItems, contains('novel:n1'));
    });
  });

  group('MCP Connect UI', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    testWidgets('SettingsScreen shows MCP Connect under BYOK and navigates',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            mcpToolHandlerProvider.overrideWithValue(_FakeMcpToolHandler()),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('MCP Connect'), 300);
      expect(find.text('MCP Connect'), findsOneWidget);

      await tester.tap(find.text('MCP Connect'));
      await tester.pumpAndSettle();

      expect(find.byType(McpConnectScreen), findsOneWidget);
      expect(find.text('Start MCP Server'), findsOneWidget);
      expect(find.text('Allow All Changes'), findsOneWidget);
      expect(find.text('Copy JSON'), findsOneWidget);
    });

    testWidgets('McpConnectScreen toggles Allow All and copies JSON',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            mcpToolHandlerProvider.overrideWithValue(_FakeMcpToolHandler()),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const McpConnectScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Allow All Changes'));
      await tester.pumpAndSettle();
      expect(
        find.text('Agent can modify all settings and data, including deletions'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(find.text('Copy JSON'), 300);
      await tester.tap(find.text('Copy JSON'));
      await tester.pump();

      expect(copiedText, isNotNull);
      expect(copiedText, contains('"mcpServers"'));
      expect(copiedText, contains('"novellie"'));
      expect(copiedText, contains('Bearer '));
    });
  });
}
