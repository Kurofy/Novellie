import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../../core/theme/theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import 'family_tree_screen.dart';
import 'mind_map_screen.dart';
import 'name_generator_screen.dart';
import 'world_atlas_screen.dart';
import 'writer_notes_screen.dart';

class ToolsHubScreen extends ConsumerWidget {
  const ToolsHubScreen({super.key});

  void _openFullscreen(BuildContext context, Widget screen) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final isIndonesian = l10n?.localeName == 'id';

    return Scaffold(
      appBar: NvAppBar(
        title: l10n?.navTools ?? 'Tools',
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin(context),
          AppSpacing.xl,
          AppSpacing.screenMargin(context),
          NvBottomNav.scrollBottomPadding(context, base: AppSpacing.x2),
        ),
        children: [
          Text(
            l10n?.writersWorkshop ?? "Writer's Workshop",
            style: AppTypography.headlineHeroMobile.copyWith(
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n?.writersWorkshopDesc ??
                'Specialized worldbuilding instruments, plot generators, and utilities.',
            style: AppTypography.bodySm.copyWith(color: c.textSecondary),
          ),

          const SizedBox(height: AppSpacing.xl),

          // Primary spotlight entry: distinct hierarchy from list-based tools.
          _SpotlightToolCard(
            title: l10n?.namesGenerator ?? 'Names Generator',
            subtitle: isIndonesian
                ? '14 asal budaya & fantasi offline, atau buat nama dengan latar belakang melalui AI (BYOK).'
                : 'Generate names across 14 cultural & fantasy datasets, or craft lore-rich names with AI (BYOK).',
            icon: Symbols.badge,
            buttonLabel: l10n?.openGenerator ?? 'Open Generator',
            onTap: () => _openFullscreen(context, const NameGeneratorScreen()),
          ),

          const SizedBox(height: AppSpacing.x2),

          Text(
            isIndonesian ? 'Kanvas Visual' : 'Visual Canvases',
            style: AppTypography.sectionTitle.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),

          // Single grouped container avoids stacked boxes and repetitive card chrome.
          NvCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                _ToolRow(
                  icon: Symbols.family_restroom,
                  title: l10n?.familyTree ?? 'Family Tree',
                  subtitle: isIndonesian
                      ? 'Silsilah dinasti dan garis keturunan multi-generasi.'
                      : 'Multi-generational family trees and royal lineages.',
                  onTap: () => _openFullscreen(context, const FamilyTreeScreen()),
                ),
                Divider(
                  height: 1,
                  indent: 68,
                  color: c.outlineVariant.withValues(alpha: 0.45),
                ),
                _ToolRow(
                  icon: Symbols.hub,
                  title: l10n?.mindMap ?? 'Mind Map',
                  subtitle: isIndonesian
                      ? 'Urutan bab, busur cerita, dan tautan ide plot.'
                      : 'Sequence chapter beats, story arcs, and plot links.',
                  onTap: () => _openFullscreen(context, const MindMapScreen()),
                ),
                Divider(
                  height: 1,
                  indent: 68,
                  color: c.outlineVariant.withValues(alpha: 0.45),
                ),
                _ToolRow(
                  icon: Symbols.map,
                  title: l10n?.worldAtlas ?? 'World Atlas',
                  subtitle: isIndonesian
                      ? 'Peta vektor SVG Azgaar & Inkarnate dengan penanda lokasi.'
                      : 'Interactive SVG maps with Codex pins and coordinates.',
                  onTap: () => _openFullscreen(context, const WorldAtlasScreen()),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.x2),

          Text(
            isIndonesian ? 'Catatan Cepat' : 'Quick Capture',
            style: AppTypography.sectionTitle.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),

          NvCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: _ToolRow(
              icon: Symbols.note_alt,
              title: l10n?.writersNotes ??
                  (isIndonesian ? 'Catatan Penulis' : 'Writer Notes'),
              subtitle: isIndonesian
                  ? 'Dialog instan, daftar tugas, dan tag yang terhubung ke novel.'
                  : 'Instant dialogue snippets, checklists, and novel-linked tags.',
              onTap: () => _openFullscreen(context, const WriterNotesScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightToolCard extends StatelessWidget {
  const _SpotlightToolCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.buttonLabel,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String buttonLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return NvCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.inset),
                ),
                child: Icon(icon, color: c.primary, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.sectionTitle.copyWith(
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            subtitle,
            style: AppTypography.bodySm.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: NvButton.primary(
              label: buttonLabel,
              onPressed: onTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.surfaceSecondary,
                borderRadius: BorderRadius.circular(AppRadius.inset),
              ),
              child: Icon(icon, color: c.textPrimary, size: 20),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.cardTitle.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.bodySm.copyWith(
                      color: c.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Symbols.chevron_right,
              color: c.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
