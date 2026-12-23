import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/theme.dart';

/// Renders Solid, Blur (Frosted Glass), or Liquid Glass surfaces powered by
/// `liquid_glass_widgets` based on the active [VisualStyle].
class AdaptiveGlassContainer extends StatelessWidget {
  const AdaptiveGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.card)),
    this.padding,
    this.margin,
    this.visualStyle,
    this.surfaceColor,
    this.borderWidth = 1.0,
    this.blurSigma,
    this.boxShadow,
    this.enableBackdropBlur = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VisualStyle? visualStyle;
  final Color? surfaceColor;
  final double borderWidth;
  final double? blurSigma;
  final List<BoxShadow>? boxShadow;
  final bool enableBackdropBlur;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = visualStyle ?? context.visualStyle;
    final baseColor = surfaceColor ?? c.surface;

    // Solid mode and non-blur list cards stay opaque matte to avoid shader cost
    // and preserve reading clarity on long lists (antislop R-10).
    if (style == VisualStyle.solid || !enableBackdropBlur) {
      return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: borderRadius,
          border: Border.all(
            color: c.outlineVariant.withValues(alpha: isDark ? 0.60 : 0.50),
            width: borderWidth,
          ),
          boxShadow: boxShadow ?? AppShadows.resolve(context, AppShadows.card),
        ),
        child: child,
      );
    }

    final isLiquid = style == VisualStyle.liquidGlass;
    final preset = isDark
        ? LiquidGlassSettings.ios27Dark
        : LiquidGlassSettings.ios27Light;
    final effectiveSettings = preset.copyWith(
      glassColor: baseColor.withValues(
        alpha: isLiquid ? (isDark ? 0.42 : 0.56) : (isDark ? 0.64 : 0.74),
      ),
      blur: blurSigma ?? (isLiquid ? 18.0 : 14.0),
    );
    final radius = borderRadius.topLeft.x.clamp(0.0, 999.0);

    return GlassContainer(
      margin: margin,
      padding: padding,
      useOwnLayer: true,
      quality: isLiquid ? GlassQuality.premium : GlassQuality.standard,
      settings: effectiveSettings,
      shape: LiquidRoundedSuperellipse(borderRadius: radius),
      child: child,
    );
  }
}
