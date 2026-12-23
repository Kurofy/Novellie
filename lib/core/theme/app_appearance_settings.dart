import 'package:flutter/material.dart';

import 'app_colors.dart';

enum VisualStyle {
  solid,
  blur,
  liquidGlass;

  String label(bool isIndo) {
    switch (this) {
      case VisualStyle.solid:
        return 'Solid';
      case VisualStyle.blur:
        return 'Blur';
      case VisualStyle.liquidGlass:
        return 'Liquid Glass';
    }
  }

  String description(bool isIndo) {
    switch (this) {
      case VisualStyle.solid:
        return isIndo
            ? 'Permukaan matte solid tanpa efek blur'
            : 'Opaque matte surface with zero blur overhead';
      case VisualStyle.blur:
        return isIndo
            ? 'Kaca buram transparan dengan latar belakang blur'
            : 'Frosted translucent glass with backdrop blur';
      case VisualStyle.liquidGlass:
        return isIndo
            ? 'Kaca refraktif dengan sorotan tepi dan lensa cair'
            : 'Refractive translucent glass with specular rim and liquid lens';
    }
  }

  static VisualStyle fromName(String? value) {
    for (final style in VisualStyle.values) {
      if (style.name == value) return style;
    }
    return VisualStyle.liquidGlass;
  }
}

enum PaletteStyle {
  neutral,
  vibrant,
  tonal,
  monochrome;

  String label(bool isIndo) {
    switch (this) {
      case PaletteStyle.neutral:
        return isIndo ? 'Netral' : 'Neutral';
      case PaletteStyle.vibrant:
        return isIndo ? 'Cerah' : 'Vibrant';
      case PaletteStyle.tonal:
        return isIndo ? 'Tonal' : 'Tonal';
      case PaletteStyle.monochrome:
        return isIndo ? 'Monokrom' : 'Monochrome';
    }
  }

  String description(bool isIndo) {
    switch (this) {
      case PaletteStyle.neutral:
        return isIndo
            ? 'Permukaan tenang dengan aksen seimbang'
            : 'Calm neutral surfaces with balanced accent';
      case PaletteStyle.vibrant:
        return isIndo
            ? 'Saturasi aksen lebih kuat dan ekspresif'
            : 'Higher saturation accents for richer contrast';
      case PaletteStyle.tonal:
        return isIndo
            ? 'Permukaan sedikit diwarnai mengikuti warna utama'
            : 'Subtle color tint carried into cards and canvas';
      case PaletteStyle.monochrome:
        return isIndo
            ? 'Skala abu-abu bersih dan fokus pada teks'
            : 'Restrained grayscale palette focused on text';
    }
  }

  static PaletteStyle fromName(String? value) {
    for (final style in PaletteStyle.values) {
      if (style.name == value) return style;
    }
    return PaletteStyle.neutral;
  }
}

enum ContrastLevel {
  standard,
  medium,
  high;

  String label(bool isIndo) {
    switch (this) {
      case ContrastLevel.standard:
        return isIndo ? 'Standar' : 'Standard';
      case ContrastLevel.medium:
        return isIndo ? 'Sedang' : 'Medium';
      case ContrastLevel.high:
        return isIndo ? 'Tinggi' : 'High';
    }
  }

  String description(bool isIndo) {
    switch (this) {
      case ContrastLevel.standard:
        return isIndo
            ? 'Kontras nyaman untuk sesi menulis panjang'
            : 'Balanced contrast for long writing sessions';
      case ContrastLevel.medium:
        return isIndo
            ? 'Garis tepi dan teks sekunder lebih tegas'
            : 'Stronger borders and sharper secondary text';
      case ContrastLevel.high:
        return isIndo
            ? 'Kontras maksimum untuk keterbacaan optimal'
            : 'Maximum separation between text, borders, and surfaces';
    }
  }

  static ContrastLevel fromName(String? value) {
    for (final level in ContrastLevel.values) {
      if (level.name == value) return level;
    }
    return ContrastLevel.standard;
  }
}

@immutable
class AppAppearanceSettings {
  final VisualStyle visualStyle;
  final ThemeMode themeMode;
  final bool collapseNavOnScroll;
  final Color seedColor;
  final AppThemeColor? presetColor;
  final PaletteStyle paletteStyle;
  final ContrastLevel contrastLevel;

  const AppAppearanceSettings({
    this.visualStyle = VisualStyle.liquidGlass,
    this.themeMode = ThemeMode.dark,
    this.collapseNavOnScroll = false,
    this.seedColor = const Color(0xFF2563EB),
    this.presetColor = AppThemeColor.ocean,
    this.paletteStyle = PaletteStyle.neutral,
    this.contrastLevel = ContrastLevel.standard,
  });

  bool get isCustomColor => presetColor == null;

  String colorSourceLabel(bool isIndo) {
    if (presetColor != null) {
      return isIndo
          ? 'Skema ${presetColor!.displayName}'
          : '${presetColor!.displayName} Scheme';
    }
    final hex = seedColor
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();
    return isIndo ? 'Kustom #$hex' : 'Custom #$hex';
  }

  AppAppearanceSettings copyWith({
    VisualStyle? visualStyle,
    ThemeMode? themeMode,
    bool? collapseNavOnScroll,
    Color? seedColor,
    AppThemeColor? presetColor,
    bool clearPresetColor = false,
    PaletteStyle? paletteStyle,
    ContrastLevel? contrastLevel,
  }) {
    return AppAppearanceSettings(
      visualStyle: visualStyle ?? this.visualStyle,
      themeMode: themeMode ?? this.themeMode,
      collapseNavOnScroll: collapseNavOnScroll ?? this.collapseNavOnScroll,
      seedColor: seedColor ?? this.seedColor,
      presetColor: clearPresetColor ? null : (presetColor ?? this.presetColor),
      paletteStyle: paletteStyle ?? this.paletteStyle,
      contrastLevel: contrastLevel ?? this.contrastLevel,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'visualStyle': visualStyle.name,
      'themeMode': themeMode.name,
      'collapseNavOnScroll': collapseNavOnScroll,
      'seedColor': seedColor.toARGB32(),
      'presetColor': presetColor?.id,
      'paletteStyle': paletteStyle.name,
      'contrastLevel': contrastLevel.name,
    };
  }

  factory AppAppearanceSettings.fromJson(Map<String, dynamic> json) {
    final rawMode = json['themeMode'] as String?;
    final mode = switch (rawMode) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    final rawPreset = json['presetColor'] as String?;
    final preset = rawPreset != null ? AppThemeColor.fromId(rawPreset) : null;

    final rawSeed = json['seedColor'];
    final seed = rawSeed is int
        ? Color(rawSeed)
        : (preset?.previewColor ?? AppThemeColor.ocean.previewColor);

    return AppAppearanceSettings(
      visualStyle: VisualStyle.fromName(json['visualStyle'] as String?),
      themeMode: mode,
      collapseNavOnScroll: json['collapseNavOnScroll'] == true,
      seedColor: seed,
      presetColor: preset,
      paletteStyle: PaletteStyle.fromName(json['paletteStyle'] as String?),
      contrastLevel: ContrastLevel.fromName(json['contrastLevel'] as String?),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppAppearanceSettings &&
        other.visualStyle == visualStyle &&
        other.themeMode == themeMode &&
        other.collapseNavOnScroll == collapseNavOnScroll &&
        other.seedColor.toARGB32() == seedColor.toARGB32() &&
        other.presetColor == presetColor &&
        other.paletteStyle == paletteStyle &&
        other.contrastLevel == contrastLevel;
  }

  @override
  int get hashCode => Object.hash(
        visualStyle,
        themeMode,
        collapseNavOnScroll,
        seedColor.toARGB32(),
        presetColor,
        paletteStyle,
        contrastLevel,
      );
}

@immutable
class AppVisualStyleExtension extends ThemeExtension<AppVisualStyleExtension> {
  final VisualStyle visualStyle;
  final PaletteStyle paletteStyle;
  final ContrastLevel contrastLevel;
  final Color seedColor;

  const AppVisualStyleExtension({
    this.visualStyle = VisualStyle.liquidGlass,
    this.paletteStyle = PaletteStyle.neutral,
    this.contrastLevel = ContrastLevel.standard,
    this.seedColor = const Color(0xFF2563EB),
  });

  @override
  AppVisualStyleExtension copyWith({
    VisualStyle? visualStyle,
    PaletteStyle? paletteStyle,
    ContrastLevel? contrastLevel,
    Color? seedColor,
  }) {
    return AppVisualStyleExtension(
      visualStyle: visualStyle ?? this.visualStyle,
      paletteStyle: paletteStyle ?? this.paletteStyle,
      contrastLevel: contrastLevel ?? this.contrastLevel,
      seedColor: seedColor ?? this.seedColor,
    );
  }

  @override
  AppVisualStyleExtension lerp(
    ThemeExtension<AppVisualStyleExtension>? other,
    double t,
  ) {
    if (other is! AppVisualStyleExtension) return this;
    return AppVisualStyleExtension(
      visualStyle: t < 0.5 ? visualStyle : other.visualStyle,
      paletteStyle: t < 0.5 ? paletteStyle : other.paletteStyle,
      contrastLevel: t < 0.5 ? contrastLevel : other.contrastLevel,
      seedColor: Color.lerp(seedColor, other.seedColor, t) ?? seedColor,
    );
  }
}

extension AppVisualStyleX on BuildContext {
  AppVisualStyleExtension get appearanceExtension =>
      Theme.of(this).extension<AppVisualStyleExtension>() ??
      const AppVisualStyleExtension();

  VisualStyle get visualStyle => appearanceExtension.visualStyle;
}
