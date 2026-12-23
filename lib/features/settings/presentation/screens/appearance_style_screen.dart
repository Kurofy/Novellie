import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../application/settings_providers.dart';

class AppearanceStyleScreen extends ConsumerStatefulWidget {
  const AppearanceStyleScreen({super.key});

  @override
  ConsumerState<AppearanceStyleScreen> createState() =>
      _AppearanceStyleScreenState();
}

class _AppearanceStyleScreenState extends ConsumerState<AppearanceStyleScreen> {
  int _previewTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final isIndo = l10n?.localeName == 'id';
    final appearance = ref.watch(appearanceSettingsProvider);
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    final effectiveDark = appearance.themeMode == ThemeMode.dark ||
        (appearance.themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: NvAppBar(
        title: isIndo ? 'Tampilan & Gaya' : 'Appearance & Style',
        showBack: true,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin(context),
          AppSpacing.xl,
          AppSpacing.screenMargin(context),
          NvBottomNav.scrollBottomPadding(context, base: AppSpacing.xl),
        ),
        children: [
          // Section 1: Theme & Glass Style
          _SectionHeading(
            title: isIndo ? 'Tema & Gaya Kaca' : 'Theme & Glass Style',
          ),
          const SizedBox(height: AppSpacing.sm),
          NvCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _IconTile(icon: Symbols.aspect_ratio, color: c.primary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isIndo ? 'Gaya visual' : 'Visual Style',
                            style: AppTypography.cardTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${appearance.visualStyle.label(isIndo)} · ${appearance.visualStyle.description(isIndo)}',
                            style: AppTypography.bodySm.copyWith(
                              color: c.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _SegmentedThreeWay<VisualStyle>(
                  values: VisualStyle.values,
                  selected: appearance.visualStyle,
                  labelBuilder: (v) => v.label(isIndo),
                  onSelected: (v) => unawaited(notifier.setVisualStyle(v)),
                ),
                const SizedBox(height: AppSpacing.md),

                // Interactive live floating pill preview (hover/drag tests Liquid Glass lens).
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.inset),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          c.primarySoft,
                          c.surfaceSecondary,
                          c.progressTrack,
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Column(
                      children: [
                        Text(
                          appearance.visualStyle == VisualStyle.liquidGlass
                              ? (isIndo
                                  ? 'Geser atau arahkan kursor pada bilah untuk mencoba lensa cair'
                                  : 'Drag or hover across the bar to test the liquid lens')
                              : (isIndo
                                  ? 'Pratinjau bilah navigasi mengambang'
                                  : 'Floating navigation bar preview'),
                          style: AppTypography.labelSm.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        MediaQuery.removePadding(
                          context: context,
                          removeBottom: true,
                          child: NvBottomNav(
                            currentIndex: _previewTabIndex,
                            visualStyleOverride: appearance.visualStyle,
                            onTap: (idx) =>
                                setState(() => _previewTabIndex = idx),
                            items: const <NvBottomNavItem>[
                              NvBottomNavItem(
                                label: 'Home',
                                icon: Symbols.cottage,
                              ),
                              NvBottomNavItem(
                                label: 'Novels',
                                icon: Symbols.menu_book,
                              ),
                              NvBottomNavItem(
                                label: 'Planning',
                                icon: Symbols.schema,
                              ),
                              NvBottomNavItem(
                                label: 'Tools',
                                icon: Symbols.handyman,
                              ),
                              NvBottomNavItem(
                                label: 'More',
                                icon: Symbols.more_horiz,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Divider(
                  height: AppSpacing.xl,
                  color: c.outlineVariant.withValues(alpha: 0.35),
                ),
                Row(
                  children: [
                    _IconTile(icon: Symbols.view_agenda, color: c.textSecondary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isIndo
                                ? 'Ciutkan bilah navigasi saat scroll'
                                : 'Collapse navigation bar on scroll',
                            style: AppTypography.cardTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isIndo
                                ? 'Ubah bilah bawah menjadi tombol bundar saat menggulir ke bawah'
                                : 'Shrink the bottom bar into a circular button while scrolling down',
                            style: AppTypography.bodySm.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Switch(
                      value: appearance.collapseNavOnScroll,
                      onChanged: (v) =>
                          unawaited(notifier.setCollapseNavOnScroll(v)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Section 2: Dark & Light Appearance
          _SectionHeading(
            title: isIndo
                ? 'Tampilan Gelap & Terang'
                : 'Dark & Light Appearance',
          ),
          const SizedBox(height: AppSpacing.sm),
          NvCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _ThemeModePreviewCard(
                        label: isIndo ? 'Mode Gelap' : 'Dark Mode',
                        isDarkPreview: true,
                        isSelected: effectiveDark,
                        accentColor: c.primary,
                        onTap: () =>
                            unawaited(notifier.setThemeMode(ThemeMode.dark)),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _ThemeModePreviewCard(
                        label: isIndo ? 'Mode Terang' : 'Light Mode',
                        isDarkPreview: false,
                        isSelected: !effectiveDark,
                        accentColor: c.primary,
                        onTap: () =>
                            unawaited(notifier.setThemeMode(ThemeMode.light)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _SegmentedThreeWay<ThemeMode>(
                  values: const <ThemeMode>[
                    ThemeMode.dark,
                    ThemeMode.light,
                    ThemeMode.system,
                  ],
                  selected: appearance.themeMode,
                  labelBuilder: (mode) {
                    switch (mode) {
                      case ThemeMode.dark:
                        return isIndo ? 'Gelap' : 'Dark';
                      case ThemeMode.light:
                        return isIndo ? 'Terang' : 'Light';
                      case ThemeMode.system:
                        return isIndo ? 'Sistem' : 'System';
                    }
                  },
                  onSelected: (mode) => unawaited(notifier.setThemeMode(mode)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Section 3: Color Customization
          _SectionHeading(
            title: isIndo ? 'Kustomisasi Warna' : 'Color Customization',
          ),
          const SizedBox(height: AppSpacing.sm),
          NvCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Active Theme Palette Header
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isIndo
                                ? 'Palet Tema Aktif'
                                : 'Active Theme Palette',
                            style: AppTypography.cardTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isIndo
                                ? 'Sumber: ${appearance.colorSourceLabel(isIndo)}'
                                : 'Source: ${appearance.colorSourceLabel(isIndo)}',
                            style: AppTypography.bodySm.copyWith(
                              color: c.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: c.previewSwatches
                          .map(
                            (swatch) => Container(
                              width: 22,
                              height: 22,
                              margin: const EdgeInsets.only(left: 6),
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.outlineVariant.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
                Divider(
                  height: AppSpacing.xl,
                  color: c.outlineVariant.withValues(alpha: 0.35),
                ),

                // Color Scheme Preset Row
                _CustomizationRow(
                  icon: Symbols.palette,
                  title: isIndo ? 'Skema warna' : 'Color Scheme',
                  subtitle: appearance.presetColor != null
                      ? (isIndo
                          ? 'Tema aplikasi mengikuti warna: ${appearance.presetColor!.displayName}'
                          : 'App theme follows preset: ${appearance.presetColor!.displayName}')
                      : (isIndo
                          ? 'Menggunakan warna kustom saat ini'
                          : 'Using custom seed color'),
                  trailing: _DonutSwatchBadge(
                    swatches: c.previewSwatches,
                    iconColor: c.textPrimary,
                  ),
                  onTap: () => _showPresetSchemeSheet(context, appearance, isIndo),
                ),
                Divider(
                  height: AppSpacing.lg,
                  color: c.outlineVariant.withValues(alpha: 0.3),
                ),

                // Custom Color Picker Row
                _CustomizationRow(
                  icon: Symbols.edit,
                  title: isIndo ? 'Warna kustom' : 'Custom Color',
                  subtitle: isIndo
                      ? 'Pilih warna sendiri atau ambil dari gambar sampul'
                      : 'Pick your own color or extract from a cover image',
                  onTap: () =>
                      _showCustomColorDialog(context, appearance, isIndo),
                ),
                Divider(
                  height: AppSpacing.lg,
                  color: c.outlineVariant.withValues(alpha: 0.3),
                ),

                // Palette Style Row
                _CustomizationRow(
                  icon: Symbols.auto_awesome_motion,
                  title: isIndo ? 'Gaya palet' : 'Palette Style',
                  subtitle: appearance.paletteStyle.label(isIndo),
                  onTap: () => _showPaletteStyleSheet(context, appearance, isIndo),
                ),
                Divider(
                  height: AppSpacing.lg,
                  color: c.outlineVariant.withValues(alpha: 0.3),
                ),

                // Contrast Level Row
                _CustomizationRow(
                  icon: Symbols.tune,
                  title: isIndo ? 'Kontras' : 'Contrast',
                  subtitle: appearance.contrastLevel.label(isIndo),
                  onTap: () => _showContrastSheet(context, appearance, isIndo),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x2),
        ],
      ),
    );
  }

  void _showPresetSchemeSheet(
    BuildContext context,
    AppAppearanceSettings appearance,
    bool isIndo,
  ) {
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    unawaited(
      showNvBottomSheet<void>(
        context: context,
        title: isIndo ? 'Pilih Skema Warna' : 'Choose Color Scheme',
        subtitle: isIndo
            ? 'Pilih warna aksen bawaan untuk seluruh aplikasi'
            : 'Choose a preset accent color for the whole app',
        child: ListView(
          shrinkWrap: true,
          children: AppThemeColor.values.map((color) {
            final isSelected = appearance.presetColor == color;
            final c = context.colors;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: InkWell(
                onTap: () {
                  unawaited(notifier.setPresetColor(color));
                  Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(AppRadius.inset),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isSelected ? c.primarySoft : c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppRadius.inset),
                    border: Border.all(
                      color: isSelected
                          ? c.primaryFill
                          : c.outlineVariant.withValues(alpha: 0.35),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color.previewColor,
                          shape: BoxShape.circle,
                        ),
                        child: isSelected
                            ? const Icon(
                                Symbols.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              color.displayName,
                              style: AppTypography.cardTitle.copyWith(
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              color.description,
                              style: AppTypography.bodySm.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showPaletteStyleSheet(
    BuildContext context,
    AppAppearanceSettings appearance,
    bool isIndo,
  ) {
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    unawaited(
      showNvBottomSheet<void>(
        context: context,
        title: isIndo ? 'Gaya Palet' : 'Palette Style',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: PaletteStyle.values.map((style) {
            final isSelected = appearance.paletteStyle == style;
            final c = context.colors;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: InkWell(
                onTap: () {
                  unawaited(notifier.setPaletteStyle(style));
                  Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(AppRadius.inset),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isSelected ? c.primarySoft : c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppRadius.inset),
                    border: Border.all(
                      color: isSelected
                          ? c.primaryFill
                          : c.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              style.label(isIndo),
                              style: AppTypography.cardTitle.copyWith(
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              style.description(isIndo),
                              style: AppTypography.bodySm.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Icon(Symbols.check_circle, color: c.primary, size: 22),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showContrastSheet(
    BuildContext context,
    AppAppearanceSettings appearance,
    bool isIndo,
  ) {
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    unawaited(
      showNvBottomSheet<void>(
        context: context,
        title: isIndo ? 'Tingkat Kontras' : 'Contrast Level',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: ContrastLevel.values.map((level) {
            final isSelected = appearance.contrastLevel == level;
            final c = context.colors;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: InkWell(
                onTap: () {
                  unawaited(notifier.setContrastLevel(level));
                  Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(AppRadius.inset),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isSelected ? c.primarySoft : c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppRadius.inset),
                    border: Border.all(
                      color: isSelected
                          ? c.primaryFill
                          : c.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              level.label(isIndo),
                              style: AppTypography.cardTitle.copyWith(
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              level.description(isIndo),
                              style: AppTypography.bodySm.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Icon(Symbols.check_circle, color: c.primary, size: 22),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _showCustomColorDialog(
    BuildContext context,
    AppAppearanceSettings appearance,
    bool isIndo,
  ) async {
    final notifier = ref.read(appearanceSettingsProvider.notifier);
    var hsl = HSLColor.fromColor(appearance.seedColor);
    var isExtracting = false;
    final hexController = TextEditingController(
      text: _colorToHex(appearance.seedColor),
    );

    final Color? picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final current = hsl.toColor();
            final c = ctx.colors;
            return AlertDialog(
              title: Text(isIndo ? 'Pilih Warna Kustom' : 'Pick Custom Color'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 56,
                      decoration: BoxDecoration(
                        color: current,
                        borderRadius: BorderRadius.circular(AppRadius.inset),
                        border: Border.all(
                          color: c.outlineVariant.withValues(alpha: 0.4),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '#${_colorToHex(current)}',
                        style: AppTypography.cardTitle.copyWith(
                          color: current.computeLuminance() > 0.5
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isIndo ? 'Rona (Hue)' : 'Hue',
                      style: AppTypography.labelMd,
                    ),
                    Slider(
                      value: hsl.hue,
                      min: 0,
                      max: 360,
                      onChanged: (v) {
                        setDialogState(() {
                          hsl = hsl.withHue(v);
                          hexController.text = _colorToHex(hsl.toColor());
                        });
                      },
                    ),
                    Text(
                      isIndo ? 'Saturasi' : 'Saturation',
                      style: AppTypography.labelMd,
                    ),
                    Slider(
                      value: hsl.saturation,
                      min: 0,
                      max: 1,
                      onChanged: (v) {
                        setDialogState(() {
                          hsl = hsl.withSaturation(v);
                          hexController.text = _colorToHex(hsl.toColor());
                        });
                      },
                    ),
                    Text(
                      isIndo ? 'Kecerahan' : 'Lightness',
                      style: AppTypography.labelMd,
                    ),
                    Slider(
                      value: hsl.lightness.clamp(0.18, 0.82),
                      min: 0.18,
                      max: 0.82,
                      onChanged: (v) {
                        setDialogState(() {
                          hsl = hsl.withLightness(v);
                          hexController.text = _colorToHex(hsl.toColor());
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    NvTextField(
                      controller: hexController,
                      labelText: 'Hex (RRGGBB)',
                      hintText: '2B5F8E',
                      onChanged: (val) {
                        final parsed = _tryParseHex(val);
                        if (parsed != null) {
                          setDialogState(() {
                            hsl = HSLColor.fromColor(parsed);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    NvButton.secondary(
                      label: isExtracting
                          ? (isIndo ? 'Mengekstrak...' : 'Extracting...')
                          : (isIndo
                              ? 'Ambil Warna dari Gambar'
                              : 'Extract Color from Image'),
                      icon: Symbols.photo_camera,
                      isLoading: isExtracting,
                      onPressed: isExtracting
                          ? null
                          : () async {
                              setDialogState(() => isExtracting = true);
                              final extracted = await _extractColorFromGallery();
                              if (!ctx.mounted) return;
                              setDialogState(() {
                                isExtracting = false;
                                if (extracted != null) {
                                  hsl = HSLColor.fromColor(extracted);
                                  hexController.text = _colorToHex(extracted);
                                }
                              });
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(isIndo ? 'Batal' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(current),
                  child: Text(isIndo ? 'Terapkan' : 'Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    hexController.dispose();
    if (picked != null) {
      await notifier.setCustomColor(picked);
    }
  }

  Future<Color?> _extractColorFromGallery() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final frame = await codec.getNextFrame();
      final byteData =
          await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();
      if (byteData == null) return null;

      final data = byteData.buffer.asUint8List();
      double bestScore = -1.0;
      Color? bestColor;
      for (var i = 0; i + 3 < data.length; i += 4) {
        final a = data[i + 3];
        if (a < 200) continue;
        final color = Color.fromARGB(255, data[i], data[i + 1], data[i + 2]);
        final hsl = HSLColor.fromColor(color);
        if (hsl.lightness < 0.15 || hsl.lightness > 0.85) continue;
        final score = hsl.saturation * (1.0 - (hsl.lightness - 0.5).abs());
        if (score > bestScore) {
          bestScore = score;
          bestColor = color;
        }
      }
      return bestColor;
    } catch (_) {
      return null;
    }
  }

  static String _colorToHex(Color color) {
    return color
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();
  }

  static Color? _tryParseHex(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) return null;
    return Color(0xFF000000 | parsed);
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xs),
      child: Text(
        title,
        style: AppTypography.labelMd.copyWith(
          color: c.textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(AppRadius.cover),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _SegmentedThreeWay<T> extends StatelessWidget {
  const _SegmentedThreeWay({
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(AppRadius.inset),
      ),
      child: Row(
        children: values.map((val) {
          final isSelected = val == selected;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: labelBuilder(val),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onSelected(val),
                  borderRadius: BorderRadius.circular(AppRadius.cover - 2),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? c.primarySoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.cover - 2),
                      border: isSelected
                          ? Border.all(
                              color: c.primaryFill.withValues(alpha: 0.45),
                            )
                          : null,
                    ),
                    child: Text(
                      labelBuilder(val),
                      style: AppTypography.labelMd.copyWith(
                        color: isSelected ? c.primary : c.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ThemeModePreviewCard extends StatelessWidget {
  const _ThemeModePreviewCard({
    required this.label,
    required this.isDarkPreview,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool isDarkPreview;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg =
        isDarkPreview ? const Color(0xFF101413) : const Color(0xFFF6F7F5);
    final innerCard =
        isDarkPreview ? const Color(0xFF1E2422) : const Color(0xFFFFFFFF);
    final headerBar =
        isDarkPreview ? const Color(0xFFE5E7EB) : const Color(0xFF1F2937);
    final mutedLine =
        isDarkPreview ? const Color(0xFF3A4240) : const Color(0xFFD5DCE0);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 86,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(
                  color: isSelected
                      ? c.primaryFill
                      : c.outlineVariant.withValues(alpha: 0.4),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 34,
                        height: 6,
                        decoration: BoxDecoration(
                          color: headerBar,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: innerCard,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 5,
                          decoration: BoxDecoration(
                            color: mutedLine,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FractionallySizedBox(
                          widthFactor: 0.58,
                          child: Container(
                            height: 5,
                            decoration: BoxDecoration(
                              color: accentColor,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.labelMd.copyWith(
                      color: isSelected ? c.textPrimary : c.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(width: 4),
                  Icon(Symbols.check_circle, size: 16, color: c.primary),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomizationRow extends StatelessWidget {
  const _CustomizationRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.inset),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            _IconTile(icon: icon, color: c.textSecondary),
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
            if (trailing != null)
              trailing!
            else
              Icon(Symbols.chevron_right, size: 20, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _DonutSwatchBadge extends StatelessWidget {
  const _DonutSwatchBadge({
    required this.swatches,
    required this.iconColor,
  });

  final List<Color> swatches;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: CustomPaint(
        painter: _DonutRingPainter(colors: swatches),
        child: Center(
          child: Icon(Symbols.edit, size: 15, color: iconColor),
        ),
      ),
    );
  }
}

class _DonutRingPainter extends CustomPainter {
  const _DonutRingPainter({required this.colors});

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.34;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = (math.pi * 2) / colors.length;

    for (var i = 0; i < colors.length; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5;
      canvas.drawArc(rect, -math.pi / 2 + i * sweep, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) =>
      oldDelegate.colors != colors;
}
