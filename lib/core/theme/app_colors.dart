import 'package:flutter/material.dart';

import 'app_appearance_settings.dart';

enum AppThemeColor {
  ocean(
    id: 'ocean',
    displayName: 'Ocean Blue',
    description: 'Current signature primary palette',
    previewColor: Color(0xFF2563EB),
    isDefault: true,
  ),
  purple(
    id: 'purple',
    displayName: 'Royal Purple',
    description: 'Creative and mystical plum hue',
    previewColor: Color(0xFF5E35B1),
    isDefault: false,
  ),
  green(
    id: 'green',
    displayName: 'Forest Green',
    description: 'Calm and natural evergreen tone',
    previewColor: Color(0xFF2E7D32),
    isDefault: false,
  ),
  red(
    id: 'red',
    displayName: 'Crimson Red',
    description: 'Bold and passionate ruby hue',
    previewColor: Color(0xFFA4262C),
    isDefault: false,
  ),
  amber(
    id: 'amber',
    displayName: 'Warm Amber',
    description: 'Golden radiant warm sunrise tone',
    previewColor: Color(0xFF8F5100),
    isDefault: false,
  ),
  teal(
    id: 'teal',
    displayName: 'Nordic Teal',
    description: 'Serene crisp coastal teal tone',
    previewColor: Color(0xFF00695C),
    isDefault: false,
  );

  const AppThemeColor({
    required this.id,
    required this.displayName,
    required this.description,
    required this.previewColor,
    required this.isDefault,
  });

  final String id;
  final String displayName;
  final String description;
  final Color previewColor;
  final bool isDefault;

  static AppThemeColor fromId(String? id) {
    if (id == null) return AppThemeColor.ocean;
    return AppThemeColor.values.firstWhere(
      (e) => e.id == id,
      orElse: () => AppThemeColor.ocean,
    );
  }
}

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.surface,
    required this.surfaceSoft,
    required this.surfaceSecondary,
    required this.surfaceHigh,
    required this.primarySoft,
    required this.timelineTrack,
    required this.progressTrack,
    required this.outlineVariant,
    required this.primaryFill,
    required this.primary,
    required this.primaryPressed,
    required this.onPrimary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.error,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSoft;
  final Color surfaceSecondary;
  final Color surfaceHigh;
  final Color primarySoft;
  final Color timelineTrack;
  final Color progressTrack;
  final Color outlineVariant;
  final Color primaryFill;
  final Color primary;
  final Color primaryPressed;
  final Color onPrimary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color error;
  final Color errorContainer;
  final Color onErrorContainer;
  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;

  static const light = AppColors(
    canvas: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    surfaceSoft: Color(0xFFF1F3F6),
    surfaceSecondary: Color(0xFFEAECEF),
    surfaceHigh: Color(0xFFDFE3E8),
    primarySoft: Color(0xFFEAF2FF),
    timelineTrack: Color(0xFFE5E8EE),
    progressTrack: Color(0xFFD5E4FA),
    outlineVariant: Color(0xFFCBD2DC),
    primaryFill: Color(0xFF1D4ED8),
    primary: Color(0xFF1E40AF),
    primaryPressed: Color(0xFF1E3A8A),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0F1419),
    textSecondary: Color(0xFF475467),
    textMuted: Color(0xFF667085),
    error: Color(0xFFBA1A1A),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF93000A),
    success: Color(0xFF166534),
    successContainer: Color(0xFFDCFCE7),
    warning: Color(0xFF8A5A00),
    warningContainer: Color(0xFFFBEBC8),
  );

  static const dark = AppColors(
    canvas: Color(0xFF0E1013),
    surface: Color(0xFF16191E),
    surfaceSoft: Color(0xFF1C2026),
    surfaceSecondary: Color(0xFF22262E),
    surfaceHigh: Color(0xFF2B303A),
    primarySoft: Color(0xFF17253D),
    timelineTrack: Color(0xFF262B35),
    progressTrack: Color(0xFF22344D),
    outlineVariant: Color(0xFF313743),
    primaryFill: Color(0xFF2563EB),
    primary: Color(0xFF7CB4FF),
    primaryPressed: Color(0xFF1D4ED8),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFF3F4F6),
    textSecondary: Color(0xFFB4BCC8),
    textMuted: Color(0xFF8892A0),
    error: Color(0xFFFFB4AB),
    errorContainer: Color(0xFF5C1A17),
    onErrorContainer: Color(0xFFFFB4AB),
    success: Color(0xFF7FD1A5),
    successContainer: Color(0xFF1B3529),
    warning: Color(0xFFF0C36B),
    warningContainer: Color(0xFF3B2D14),
  );

  static AppColors lightFor([AppThemeColor themeColor = AppThemeColor.ocean]) {
    switch (themeColor) {
      case AppThemeColor.ocean:
        return light;
      case AppThemeColor.purple:
        return light.copyWith(
          primary: const Color(0xFF5E35B1),
          primaryFill: const Color(0xFF5E35B1),
          primaryPressed: const Color(0xFF4527A0),
          primarySoft: const Color(0xFFF3E5F5),
          progressTrack: const Color(0xFFE1BEE7),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.green:
        return light.copyWith(
          primary: const Color(0xFF2E7D32),
          primaryFill: const Color(0xFF2E7D32),
          primaryPressed: const Color(0xFF1B5E20),
          primarySoft: const Color(0xFFE8F5E9),
          progressTrack: const Color(0xFFC8E6C9),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.red:
        return light.copyWith(
          primary: const Color(0xFFA4262C),
          primaryFill: const Color(0xFFA4262C),
          primaryPressed: const Color(0xFF8B1E22),
          primarySoft: const Color(0xFFFFEBEE),
          progressTrack: const Color(0xFFFFCDD2),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.amber:
        return light.copyWith(
          primary: const Color(0xFF8F5100),
          primaryFill: const Color(0xFF8F5100),
          primaryPressed: const Color(0xFF6D3D00),
          primarySoft: const Color(0xFFFFF8E1),
          progressTrack: const Color(0xFFFFE082),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.teal:
        return light.copyWith(
          primary: const Color(0xFF00695C),
          primaryFill: const Color(0xFF00695C),
          primaryPressed: const Color(0xFF004D40),
          primarySoft: const Color(0xFFE0F2F1),
          progressTrack: const Color(0xFFB2DFDB),
          onPrimary: const Color(0xFFFFFFFF),
        );
    }
  }

  static AppColors darkFor([AppThemeColor themeColor = AppThemeColor.ocean]) {
    switch (themeColor) {
      case AppThemeColor.ocean:
        return dark;
      case AppThemeColor.purple:
        return dark.copyWith(
          primary: const Color(0xFFD0BCFF),
          primaryFill: const Color(0xFF7C4DFF),
          primaryPressed: const Color(0xFF651FFF),
          primarySoft: const Color(0xFF381E72),
          progressTrack: const Color(0xFF4F378B),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.green:
        return dark.copyWith(
          primary: const Color(0xFF81C784),
          primaryFill: const Color(0xFF047857),
          primaryPressed: const Color(0xFF065F46),
          primarySoft: const Color(0xFF1B4332),
          progressTrack: const Color(0xFF2D6A4F),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.red:
        return dark.copyWith(
          primary: const Color(0xFFFF8A80),
          primaryFill: const Color(0xFFDC2626),
          primaryPressed: const Color(0xFFB91C1C),
          primarySoft: const Color(0xFF4A181A),
          progressTrack: const Color(0xFF6B2628),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.amber:
        return dark.copyWith(
          primary: const Color(0xFFFFB74D),
          primaryFill: const Color(0xFFB45309),
          primaryPressed: const Color(0xFF92400E),
          primarySoft: const Color(0xFF3E2700),
          progressTrack: const Color(0xFF5D3900),
          onPrimary: const Color(0xFFFFFFFF),
        );
      case AppThemeColor.teal:
        return dark.copyWith(
          primary: const Color(0xFF4DB6AC),
          primaryFill: const Color(0xFF0F766E),
          primaryPressed: const Color(0xFF115E59),
          primarySoft: const Color(0xFF003737),
          progressTrack: const Color(0xFF004D4D),
          onPrimary: const Color(0xFFFFFFFF),
        );
    }
  }

  /// Resolves WCAG-AA calibrated AppColors from full appearance settings.
  static AppColors fromAppearance(
    Brightness brightness,
    AppAppearanceSettings settings,
  ) {
    final isDark = brightness == Brightness.dark;
    if (settings.presetColor != null &&
        settings.paletteStyle == PaletteStyle.neutral &&
        settings.contrastLevel == ContrastLevel.standard) {
      return isDark
          ? darkFor(settings.presetColor!)
          : lightFor(settings.presetColor!);
    }

    final hsl = HSLColor.fromColor(settings.seedColor);
    final double satFactor = switch (settings.paletteStyle) {
      PaletteStyle.neutral => 0.85,
      PaletteStyle.vibrant => 1.25,
      PaletteStyle.tonal => 0.95,
      PaletteStyle.monochrome => 0.0,
    };
    final sat = (hsl.saturation * satFactor).clamp(0.0, 0.92);
    final hue = hsl.hue;

    final Color primary;
    final Color primaryFill;
    final Color primaryPressed;
    final Color primarySoft;
    final Color progressTrack;
    final Color onPrimary;

    if (isDark) {
      final double primaryLightness = switch (settings.contrastLevel) {
        ContrastLevel.standard => 0.78,
        ContrastLevel.medium => 0.84,
        ContrastLevel.high => 0.90,
      };
      final double fillLightness = switch (settings.contrastLevel) {
        ContrastLevel.standard => 0.42,
        ContrastLevel.medium => 0.36,
        ContrastLevel.high => 0.30,
      };
      primary = HSLColor.fromAHSL(1, hue, sat, primaryLightness).toColor();
      primaryFill =
          HSLColor.fromAHSL(1, hue, sat.clamp(0.0, 0.85), fillLightness)
              .toColor();
      primaryPressed = HSLColor.fromAHSL(
        1,
        hue,
        sat.clamp(0.0, 0.85),
        (fillLightness - 0.08).clamp(0.15, 0.8),
      ).toColor();
      primarySoft =
          HSLColor.fromAHSL(1, hue, (sat * 0.55).clamp(0.0, 0.45), 0.19)
              .toColor();
      progressTrack =
          HSLColor.fromAHSL(1, hue, (sat * 0.45).clamp(0.0, 0.40), 0.25)
              .toColor();
      onPrimary = Colors.white;
    } else {
      final double primaryLightness = switch (settings.contrastLevel) {
        ContrastLevel.standard => 0.34,
        ContrastLevel.medium => 0.28,
        ContrastLevel.high => 0.22,
      };
      primary =
          HSLColor.fromAHSL(1, hue, sat.clamp(0.0, 0.88), primaryLightness)
              .toColor();
      primaryFill = primary;
      primaryPressed = HSLColor.fromAHSL(
        1,
        hue,
        sat.clamp(0.0, 0.88),
        (primaryLightness - 0.07).clamp(0.12, 0.7),
      ).toColor();
      primarySoft =
          HSLColor.fromAHSL(1, hue, (sat * 0.45).clamp(0.0, 0.42), 0.93)
              .toColor();
      progressTrack =
          HSLColor.fromAHSL(1, hue, (sat * 0.42).clamp(0.0, 0.40), 0.86)
              .toColor();
      onPrimary = Colors.white;
    }

    var resolved = (isDark ? dark : light).copyWith(
      primary: primary,
      primaryFill: primaryFill,
      primaryPressed: primaryPressed,
      primarySoft: primarySoft,
      progressTrack: progressTrack,
      onPrimary: onPrimary,
    );

    if (settings.paletteStyle == PaletteStyle.tonal) {
      final tintAlpha = isDark ? 0.07 : 0.05;
      resolved = resolved.copyWith(
        canvas: Color.alphaBlend(primary.withValues(alpha: tintAlpha), resolved.canvas),
        surface: Color.alphaBlend(primary.withValues(alpha: tintAlpha * 0.6), resolved.surface),
        surfaceSecondary: Color.alphaBlend(
          primary.withValues(alpha: tintAlpha * 1.2),
          resolved.surfaceSecondary,
        ),
      );
    } else if (settings.paletteStyle == PaletteStyle.monochrome) {
      resolved = resolved.copyWith(
        canvas: isDark ? const Color(0xFF121214) : const Color(0xFFF5F5F7),
        surface: isDark ? const Color(0xFF1A1A1D) : const Color(0xFFFFFFFF),
        surfaceSoft: isDark ? const Color(0xFF222226) : const Color(0xFFF8F8FA),
        surfaceSecondary:
            isDark ? const Color(0xFF2A2A2F) : const Color(0xFFEEEEF1),
        surfaceHigh: isDark ? const Color(0xFF34343B) : const Color(0xFFE4E4E9),
      );
    }

    if (settings.contrastLevel == ContrastLevel.medium) {
      resolved = resolved.copyWith(
        textSecondary:
            isDark ? const Color(0xFFE5E7EB) : const Color(0xFF374151),
        outlineVariant:
            isDark ? const Color(0xFF5D6760) : const Color(0xFF9CA3AF),
      );
    } else if (settings.contrastLevel == ContrastLevel.high) {
      resolved = resolved.copyWith(
        canvas: isDark ? const Color(0xFF0B0E0C) : const Color(0xFFFFFFFF),
        surface: isDark ? const Color(0xFF141816) : const Color(0xFFFFFFFF),
        textPrimary: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
        textSecondary:
            isDark ? const Color(0xFFF3F4F6) : const Color(0xFF1F2937),
        textMuted: isDark ? const Color(0xFFD1D5DB) : const Color(0xFF374151),
        outlineVariant:
            isDark ? const Color(0xFF8B968F) : const Color(0xFF4B5563),
      );
    }

    return resolved;
  }

  List<Color> get previewSwatches => <Color>[
        primary,
        primaryFill,
        primarySoft,
        surfaceHigh,
      ];

  @override
  AppColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSoft,
    Color? surfaceSecondary,
    Color? surfaceHigh,
    Color? primarySoft,
    Color? timelineTrack,
    Color? progressTrack,
    Color? outlineVariant,
    Color? primaryFill,
    Color? primary,
    Color? primaryPressed,
    Color? onPrimary,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? error,
    Color? errorContainer,
    Color? onErrorContainer,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
  }) {
    return AppColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      primarySoft: primarySoft ?? this.primarySoft,
      timelineTrack: timelineTrack ?? this.timelineTrack,
      progressTrack: progressTrack ?? this.progressTrack,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      primaryFill: primaryFill ?? this.primaryFill,
      primary: primary ?? this.primary,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      onPrimary: onPrimary ?? this.onPrimary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      onErrorContainer: onErrorContainer ?? this.onErrorContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t) ?? surfaceSoft,
      surfaceSecondary:
          Color.lerp(surfaceSecondary, other.surfaceSecondary, t) ??
              surfaceSecondary,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t) ?? surfaceHigh,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      timelineTrack:
          Color.lerp(timelineTrack, other.timelineTrack, t) ?? timelineTrack,
      progressTrack:
          Color.lerp(progressTrack, other.progressTrack, t) ?? progressTrack,
      outlineVariant:
          Color.lerp(outlineVariant, other.outlineVariant, t) ?? outlineVariant,
      primaryFill: Color.lerp(primaryFill, other.primaryFill, t) ?? primaryFill,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryPressed:
          Color.lerp(primaryPressed, other.primaryPressed, t) ?? primaryPressed,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      error: Color.lerp(error, other.error, t) ?? error,
      errorContainer:
          Color.lerp(errorContainer, other.errorContainer, t) ?? errorContainer,
      onErrorContainer:
          Color.lerp(onErrorContainer, other.onErrorContainer, t) ??
              onErrorContainer,
      success: Color.lerp(success, other.success, t) ?? success,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t) ??
              successContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
              warningContainer,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
