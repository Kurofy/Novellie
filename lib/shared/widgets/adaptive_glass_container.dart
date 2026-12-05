import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';

/// Renders Solid, Blur (Frosted Glass), or Liquid Glass surfaces based on active VisualStyle.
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

    if (style == VisualStyle.solid) {
      return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: borderRadius,
          border: Border.all(
            color: c.outlineVariant.withValues(alpha: isDark ? 0.55 : 0.45),
            width: borderWidth,
          ),
          boxShadow: boxShadow ?? AppShadows.resolve(context, AppShadows.card),
        ),
        child: child,
      );
    }

    final isLiquid = style == VisualStyle.liquidGlass;
    final effectiveSigma = blurSigma ?? (isLiquid ? 20.0 : 18.0);
    final tintAlpha = isLiquid
        ? (isDark ? 0.50 : 0.62)
        : (isDark ? 0.66 : 0.76);
    final tintColor = baseColor.withValues(alpha: tintAlpha);

    Widget surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: borderRadius,
        gradient: isLiquid
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Colors.white.withValues(alpha: isDark ? 0.14 : 0.42),
                  tintColor,
                  Colors.white.withValues(alpha: isDark ? 0.06 : 0.22),
                ],
                stops: const <double>[0.0, 0.52, 1.0],
              )
            : null,
        border: isLiquid
            ? null
            : Border.all(
                color: Colors.white.withValues(alpha: isDark ? 0.16 : 0.55),
                width: borderWidth,
              ),
      ),
      child: child,
    );

    if (isLiquid) {
      surface = CustomPaint(
        foregroundPainter: _LiquidSpecularRimPainter(
          borderRadius: borderRadius,
          strokeWidth: borderWidth,
          isDark: isDark,
          accentColor: c.primary,
        ),
        child: surface,
      );
    }

    final clipped = ClipRRect(
      borderRadius: borderRadius,
      child: enableBackdropBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: effectiveSigma,
                sigmaY: effectiveSigma,
              ),
              child: surface,
            )
          : surface,
    );

    return RepaintBoundary(
      child: Container(
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: boxShadow ??
              <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
                  blurRadius: isLiquid ? 24 : 18,
                  offset: const Offset(0, 8),
                ),
              ],
        ),
        child: clipped,
      ),
    );
  }
}

class _LiquidSpecularRimPainter extends CustomPainter {
  const _LiquidSpecularRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.isDark,
    required this.accentColor,
  });

  final BorderRadius borderRadius;
  final double strokeWidth;
  final bool isDark;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(strokeWidth * 0.5);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Colors.white.withValues(alpha: isDark ? 0.42 : 0.85),
          accentColor.withValues(alpha: isDark ? 0.16 : 0.22),
          Colors.white.withValues(alpha: isDark ? 0.08 : 0.28),
          Colors.white.withValues(alpha: isDark ? 0.28 : 0.65),
        ],
        stops: const <double>[0.0, 0.34, 0.68, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accentColor != accentColor;
  }
}
