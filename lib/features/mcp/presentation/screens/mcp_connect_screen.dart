import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../application/mcp_providers.dart';
import '../../domain/models/mcp_config_model.dart';

class McpConnectScreen extends ConsumerStatefulWidget {
  const McpConnectScreen({super.key});

  @override
  ConsumerState<McpConnectScreen> createState() => _McpConnectScreenState();
}

class _McpConnectScreenState extends ConsumerState<McpConnectScreen> {
  late TextEditingController _portController;
  String? _portError;
  bool _copied = false;
  Timer? _copiedResetTimer;

  @override
  void initState() {
    super.initState();
    final initialPort = ref.read(mcpServerProvider).config.port;
    _portController = TextEditingController(text: initialPort.toString());
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _applyPort(bool isIndo) async {
    final parsed = int.tryParse(_portController.text.trim());
    if (parsed == null ||
        parsed < McpConfig.minPort ||
        parsed > McpConfig.maxPort) {
      setState(() {
        _portError = isIndo
            ? 'Port harus antara ${McpConfig.minPort} dan ${McpConfig.maxPort}.'
            : 'Port must be between ${McpConfig.minPort} and ${McpConfig.maxPort}.';
      });
      return;
    }

    setState(() => _portError = null);
    final err = await ref.read(mcpServerProvider.notifier).setPort(parsed);
    if (!mounted) return;
    if (err != null) {
      setState(() => _portError = err);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isIndo ? 'Port MCP diperbarui ke $parsed.' : 'MCP port updated to $parsed.',
        ),
      ),
    );
  }

  Future<void> _copyConfigJson(String jsonText, bool isIndo) async {
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (!mounted) return;

    _copiedResetTimer?.cancel();
    setState(() => _copied = true);
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isIndo
              ? 'Konfigurasi JSON MCP disalin ke papan klip.'
              : 'MCP JSON configuration copied to clipboard.',
        ),
      ),
    );
  }

  Future<void> _rotateToken(bool isIndo) async {
    await ref.read(mcpServerProvider.notifier).regenerateToken();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isIndo
              ? 'Token akses baru dibuat. Salin ulang JSON ke agen AI Anda.'
              : 'New access token generated. Copy the updated JSON to your AI agent.',
        ),
      ),
    );
  }

  IconData _scopeIcon(McpPermissionScope scope) {
    switch (scope) {
      case McpPermissionScope.appSettings:
        return Symbols.tune;
      case McpPermissionScope.novels:
        return Symbols.menu_book;
      case McpPermissionScope.chapters:
        return Symbols.article;
      case McpPermissionScope.characters:
        return Symbols.person;
      case McpPermissionScope.world:
        return Symbols.public;
      case McpPermissionScope.planning:
        return Symbols.timeline;
      case McpPermissionScope.destructive:
        return Symbols.delete_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final isIndo = l10n?.localeName == 'id';
    final state = ref.watch(mcpServerProvider);
    final notifier = ref.read(mcpServerProvider.notifier);

    final statusColor = switch (state.status) {
      McpServerStatus.running => c.success,
      McpServerStatus.starting => c.warning,
      McpServerStatus.error => c.error,
      McpServerStatus.stopped => c.textMuted,
    };

    final statusLabel = switch (state.status) {
      McpServerStatus.running => isIndo ? 'Server Aktif' : 'Server Running',
      McpServerStatus.starting => isIndo ? 'Memulai Server...' : 'Starting Server...',
      McpServerStatus.error => isIndo ? 'Server Gagal' : 'Server Error',
      McpServerStatus.stopped => isIndo ? 'Server Mati' : 'Server Stopped',
    };

    final standardScopes = McpPermissionScope.values
        .where((s) => s != McpPermissionScope.destructive)
        .toList();

    return Scaffold(
      appBar: NvAppBar(
        title: isIndo ? 'Koneksi MCP' : 'MCP Connect',
        showBack: true,
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.screenMargin(context),
          vertical: AppSpacing.xl,
        ),
        children: [
          // Focal control card: server power, status, endpoint, and port/LAN config.
          NvCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: state.isRunning ? c.successContainer : c.surfaceSecondary,
                        borderRadius: BorderRadius.circular(AppRadius.tile),
                      ),
                      child: Icon(
                        Symbols.hub,
                        size: 22,
                        color: state.isRunning ? c.success : c.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isIndo ? 'Server MCP Lokal' : 'Local MCP Server',
                            style: AppTypography.cardTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs + 2),
                              Flexible(
                                child: Text(
                                  statusLabel,
                                  style: AppTypography.labelMd.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  state.isRunning
                      ? (isIndo
                          ? 'Mendengarkan di ${state.endpointUrl} (${state.requestCount} permintaan diterima).'
                          : 'Listening on ${state.endpointUrl} (${state.requestCount} requests handled).')
                      : (isIndo
                          ? 'Nyalakan server untuk mengizinkan agen AI lokal terhubung ke ruang kerja Novellie melalui MCP.'
                          : 'Turn on the server to let an external AI agent connect to Novellie over MCP.'),
                  style: AppTypography.bodySm.copyWith(color: c.textSecondary),
                ),
                if (state.status == McpServerStatus.error &&
                    state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: c.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadius.inset),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Symbols.error,
                          size: 18,
                          color: c.onErrorContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            isIndo
                                ? 'Gagal memulai server: ${state.errorMessage}. Coba gunakan port lain.'
                                : 'Could not start server: ${state.errorMessage}. Try another port.',
                            style: AppTypography.bodySm.copyWith(
                              color: c.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: state.isRunning
                      ? NvButton.destructive(
                          label: isIndo ? 'Hentikan Server MCP' : 'Stop MCP Server',
                          icon: Symbols.link_off,
                          onPressed: () => unawaited(notifier.stop()),
                        )
                      : NvButton.primary(
                          label: isIndo ? 'Nyalakan Server MCP' : 'Start MCP Server',
                          icon: Symbols.link,
                          isLoading: state.isStarting,
                          onPressed: state.isStarting
                              ? null
                              : () => unawaited(notifier.start()),
                        ),
                ),
                const Divider(height: AppSpacing.x2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: NvTextField(
                        controller: _portController,
                        labelText: isIndo ? 'Port Server' : 'Server Port',
                        hintText: McpConfig.defaultPort.toString(),
                        errorText: _portError,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => unawaited(_applyPort(isIndo)),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: NvButton.secondary(
                        label: isIndo ? 'Terapkan' : 'Apply',
                        onPressed: () => unawaited(_applyPort(isIndo)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _PermissionToggleRow(
                  icon: Symbols.public,
                  title: isIndo ? 'Izinkan Akses Jaringan Lokal (LAN)' : 'Allow Local Network (LAN)',
                  subtitle: isIndo
                      ? 'Aktifkan hanya jika agen AI berjalan di perangkat lain pada Wi-Fi yang sama'
                      : 'Enable only if your AI agent runs on another device on the same Wi-Fi',
                  value: state.config.allowLan,
                  onChanged: (value) => unawaited(notifier.setAllowLan(value)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x2),

          // Permissions section: master Allow All toggle plus granular change scopes.
          Text(
            isIndo ? 'Izin Perubahan Agen' : 'Allowed Changes',
            style: AppTypography.sectionTitle.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isIndo
                ? 'Akses baca tetap tersedia saat server aktif. Pilih bagian mana yang boleh diubah agen AI. Kunci API BYOK tidak pernah dibagikan.'
                : 'Read access stays available while the server is running. Choose what AI agents are allowed to change. BYOK API keys are never exposed.',
            style: AppTypography.bodySm.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          NvCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: state.config.allowAll ? c.primarySoft : c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppRadius.inset),
                    border: Border.all(
                      color: state.config.allowAll
                          ? c.primaryFill
                          : c.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: _PermissionToggleRow(
                    icon: Symbols.shield,
                    iconColor: state.config.allowAll ? c.primary : c.textSecondary,
                    title: isIndo ? 'Izinkan Semua Perubahan' : 'Allow All Changes',
                    subtitle: state.config.allowAll
                        ? (isIndo
                            ? 'Agen dapat mengubah semua pengaturan dan data, termasuk menghapus item'
                            : 'Agent can modify all settings and data, including deletions')
                        : (state.config.isReadOnly
                            ? (isIndo
                                ? 'Mode baca saja: agen tidak dapat mengubah data apa pun'
                                : 'Read-only mode: agent cannot modify any data')
                            : (isIndo
                                ? '${state.config.allowedScopes.length} dari ${McpPermissionScope.values.length} izin aktif'
                                : '${state.config.allowedScopes.length} of ${McpPermissionScope.values.length} permissions enabled')),
                    value: state.config.allowAll,
                    onChanged: (value) => unawaited(notifier.setAllowAll(value)),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < standardScopes.length; i++) ...[
                  _PermissionToggleRow(
                    icon: _scopeIcon(standardScopes[i]),
                    title: standardScopes[i].label(isIndo),
                    subtitle: standardScopes[i].description(isIndo),
                    value: state.config.isAllowed(standardScopes[i]),
                    onChanged: (value) => unawaited(
                      notifier.setScopeAllowed(standardScopes[i], value),
                    ),
                  ),
                  if (i < standardScopes.length - 1)
                    Divider(
                      height: AppSpacing.lg,
                      color: c.outlineVariant.withValues(alpha: 0.35),
                    ),
                ],
                Divider(
                  height: AppSpacing.xl,
                  color: c.outlineVariant.withValues(alpha: 0.5),
                ),
                _PermissionToggleRow(
                  icon: _scopeIcon(McpPermissionScope.destructive),
                  iconColor: state.config.isAllowed(McpPermissionScope.destructive)
                      ? c.error
                      : c.textSecondary,
                  title: McpPermissionScope.destructive.label(isIndo),
                  subtitle: McpPermissionScope.destructive.description(isIndo),
                  value: state.config.isAllowed(McpPermissionScope.destructive),
                  onChanged: (value) => unawaited(
                    notifier.setScopeAllowed(
                      McpPermissionScope.destructive,
                      value,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x2),

          // Agent connection JSON section.
          Text(
            isIndo ? 'Konfigurasi JSON Agen AI' : 'AI Agent Connection JSON',
            style: AppTypography.sectionTitle.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isIndo
                ? 'Tempel JSON ini ke konfigurasi server MCP pada agen AI Anda (Claude Desktop, Cursor, VS Code, atau klien MCP lainnya).'
                : 'Paste this JSON into your AI agent MCP server configuration (Claude Desktop, Cursor, VS Code, or any Streamable HTTP MCP client).',
            style: AppTypography.bodySm.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          NvCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Symbols.code, size: 18, color: c.primary),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Expanded(
                      child: Text(
                        'mcp.json',
                        style: AppTypography.labelMd.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      state.isRunning
                          ? (isIndo ? 'Siap terhubung' : 'Ready')
                          : (isIndo ? 'Server belum aktif' : 'Start server first'),
                      style: AppTypography.labelSm.copyWith(
                        color: state.isRunning ? c.success : c.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppRadius.inset),
                    border: Border.all(
                      color: c.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: SelectableText(
                    state.clientConfigJson,
                    style: AppEditorTypography.resolveTextStyle(
                      fontSize: 12.5,
                      fontFamily: 'Monospace',
                      color: c.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final copyBtn = NvButton.tonal(
                      label: _copied
                          ? (isIndo ? 'Tersalin' : 'Copied')
                          : (isIndo ? 'Salin JSON' : 'Copy JSON'),
                      icon: _copied ? Symbols.check : Symbols.content_copy,
                      onPressed: () => unawaited(
                        _copyConfigJson(state.clientConfigJson, isIndo),
                      ),
                    );
                    final rotateBtn = NvButton.secondary(
                      label: isIndo ? 'Token Baru' : 'Rotate Token',
                      icon: Symbols.refresh,
                      onPressed: () => unawaited(_rotateToken(isIndo)),
                    );

                    if (constraints.maxWidth < 320) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          copyBtn,
                          const SizedBox(height: AppSpacing.sm),
                          rotateBtn,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: copyBtn),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: rotateBtn),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _PermissionToggleRow extends StatelessWidget {
  const _PermissionToggleRow({
    required this.icon,
    this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      toggled: value,
      label: title,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(AppRadius.inset),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: iconColor ?? (value ? c.primary : c.textSecondary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.cardTitle.copyWith(
                        fontSize: 15,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.bodySm.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Switch(
                value: value,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
