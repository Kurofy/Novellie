import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/theme.dart';
import 'adaptive_glass_container.dart';

class NvBottomNavItem {
  const NvBottomNavItem({
    required this.label,
    required this.icon,
    this.badgeCount,
  });

  final String label;
  final IconData icon;
  final int? badgeCount;
}

class NvBottomNav extends StatefulWidget {
  const NvBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.isCollapsed = false,
    this.onExpand,
    this.visualStyleOverride,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NvBottomNavItem> items;
  final bool isCollapsed;
  final VoidCallback? onExpand;
  final VisualStyle? visualStyleOverride;

  @override
  State<NvBottomNav> createState() => _NvBottomNavState();
}

class _NvBottomNavState extends State<NvBottomNav>
    with TickerProviderStateMixin {
  static const double _pillHeight = 62.0;
  static const double _horizontalPadding = 6.0;
  static const double _lensDiameter = 72.0;
  static const SpringDescription _snapSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 25.0,
  );

  static Future<ui.FragmentProgram?>? _cachedProgramFuture;

  static Future<ui.FragmentProgram?> _loadShaderProgram() {
    return _cachedProgramFuture ??= ui.FragmentProgram.fromAsset(
      'shaders/liquid_lens.frag',
    ).then<ui.FragmentProgram?>((p) => p).catchError((Object _) => null);
  }

  late final AnimationController _indicatorController;
  late final AnimationController _lensIntensityController;
  ui.FragmentProgram? _shaderProgram;
  bool _isDragging = false;
  bool _isHovering = false;
  int? _previewIndex;

  @override
  void initState() {
    super.initState();
    _indicatorController = AnimationController.unbounded(
      vsync: this,
      value: widget.currentIndex.toDouble(),
    );
    _lensIntensityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 240),
    );
    unawaited(_initShader());
  }

  Future<void> _initShader() async {
    final program = await _loadShaderProgram();
    if (mounted && program != null) {
      setState(() => _shaderProgram = program);
    }
  }

  @override
  void didUpdateWidget(covariant NvBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && !_isDragging) {
      _springToIndex(widget.currentIndex);
    }
  }

  @override
  void dispose() {
    _indicatorController.dispose();
    _lensIntensityController.dispose();
    super.dispose();
  }

  void _springToIndex(int targetIndex, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      _snapSpring,
      _indicatorController.value,
      targetIndex.toDouble(),
      velocity,
    );
    unawaited(_indicatorController.animateWith(simulation));
  }

  double _fractionalIndexForX(double localX, double pillWidth) {
    final count = widget.items.length;
    if (count <= 1) return 0.0;
    final usable = (pillWidth - _horizontalPadding * 2).clamp(1.0, double.infinity);
    final slotWidth = usable / count;
    final raw = ((localX - _horizontalPadding) / slotWidth) - 0.5;
    return raw.clamp(0.0, (count - 1).toDouble());
  }

  int _nearestIndex(double fractionalIndex) {
    if (widget.items.isEmpty) return 0;
    return fractionalIndex.round().clamp(0, widget.items.length - 1);
  }

  double _centerXForFractionalIndex(double index, double pillWidth) {
    final count = widget.items.length;
    if (count == 0) return pillWidth / 2;
    final usable = pillWidth - _horizontalPadding * 2;
    final slotWidth = usable / count;
    return _horizontalPadding + (index + 0.5) * slotWidth;
  }

  void _handlePointerMove(double localX, double pillWidth, {required bool isDrag}) {
    final frac = _fractionalIndexForX(localX, pillWidth);
    _indicatorController.value = frac;
    final nearest = _nearestIndex(frac);
    if (_previewIndex != nearest) {
      setState(() => _previewIndex = nearest);
    }
    if (isDrag) {
      _isDragging = true;
    } else {
      _isHovering = true;
    }
    if (_lensIntensityController.status != AnimationStatus.forward &&
        _lensIntensityController.value < 1.0) {
      unawaited(_lensIntensityController.forward());
    }
  }

  void _handleDragEnd(double velocityPxPerSec, double pillWidth) {
    final count = widget.items.length;
    final usable = (pillWidth - _horizontalPadding * 2).clamp(1.0, double.infinity);
    final slotWidth = usable / (count == 0 ? 1 : count);
    final target = _nearestIndex(_indicatorController.value);
    final indexVelocity = (velocityPxPerSec / slotWidth).clamp(-8.0, 8.0);

    _isDragging = false;
    setState(() => _previewIndex = null);
    _springToIndex(target, velocity: indexVelocity);
    if (!_isHovering) {
      unawaited(_lensIntensityController.reverse());
    }
    if (target != widget.currentIndex) {
      widget.onTap(target);
    }
  }

  void _handleHoverExit() {
    _isHovering = false;
    if (_isDragging) return;
    setState(() => _previewIndex = null);
    _springToIndex(widget.currentIndex);
    unawaited(_lensIntensityController.reverse());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = widget.visualStyleOverride ?? context.visualStyle;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final activeItem = widget.items.isNotEmpty
        ? widget.items[widget.currentIndex.clamp(0, widget.items.length - 1)]
        : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding + 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return ScaleTransition(
              scale: Tween<double>(begin: 0.86, end: 1.0).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: widget.isCollapsed && activeItem != null
              ? _buildCollapsedCircle(context, activeItem, style)
              : _buildFullPill(context, c, isDark, style),
        ),
      ),
    );
  }

  Widget _buildCollapsedCircle(
    BuildContext context,
    NvBottomNavItem activeItem,
    VisualStyle style,
  ) {
    final c = context.colors;
    return Semantics(
      key: const ValueKey<String>('nv_nav_collapsed'),
      button: true,
      label: '${activeItem.label}, expand navigation bar',
      child: Tooltip(
        message: activeItem.label,
        child: GestureDetector(
          onTap: widget.onExpand,
          child: SizedBox(
            width: 58,
            height: 58,
            child: AdaptiveGlassContainer(
              visualStyle: style,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Center(
                child: Icon(
                  activeItem.icon,
                  size: 24,
                  color: c.primary,
                  fill: 1.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFullPill(
    BuildContext context,
    AppColors c,
    bool isDark,
    VisualStyle style,
  ) {
    final isLiquid = style == VisualStyle.liquidGlass;
    return ConstrainedBox(
      key: const ValueKey<String>('nv_nav_expanded'),
      constraints: const BoxConstraints(maxWidth: 500),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pillWidth = constraints.maxWidth;
          final slotCount = widget.items.isEmpty ? 1 : widget.items.length;
          final usable = (pillWidth - _horizontalPadding * 2).clamp(1.0, double.infinity);
          final slotWidth = usable / slotCount;
          final circleSize = (slotWidth - 4).clamp(46.0, 56.0);

          Widget bar = SizedBox(
            height: _pillHeight,
            width: pillWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Base floating stadium pill surface.
                Positioned.fill(
                  child: AdaptiveGlassContainer(
                    visualStyle: style,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: const SizedBox.expand(),
                  ),
                ),

                // Sliding circular active tab highlight.
                AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[
                    _indicatorController,
                    _lensIntensityController,
                  ]),
                  builder: (context, _) {
                    final centerX = _centerXForFractionalIndex(
                      _indicatorController.value,
                      pillWidth,
                    );
                    final hideCircle = isLiquid
                        ? (1.0 - _lensIntensityController.value * 0.85)
                        : 1.0;
                    return Positioned(
                      left: centerX - circleSize / 2,
                      top: (_pillHeight - circleSize) / 2,
                      width: circleSize,
                      height: circleSize,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: hideCircle.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: style == VisualStyle.solid
                                  ? c.primarySoft
                                  : c.primary.withValues(
                                      alpha: isDark ? 0.22 : 0.16,
                                    ),
                              border: Border.all(
                                color: style == VisualStyle.solid
                                    ? c.outlineVariant.withValues(alpha: 0.45)
                                    : Colors.white.withValues(
                                        alpha: isDark ? 0.28 : 0.65,
                                      ),
                                width: 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Interactive tab icon row.
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: _horizontalPadding,
                    ),
                    child: _buildIconRow(
                      c: c,
                      highlightedIndex: _previewIndex ?? widget.currentIndex,
                      interactive: true,
                      iconScale: 1.0,
                    ),
                  ),
                ),

                // Magnifying curved Liquid Glass droplet overlay (Liquid Glass mode).
                if (isLiquid)
                  AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[
                      _indicatorController,
                      _lensIntensityController,
                    ]),
                    builder: (context, _) {
                      final intensity = _lensIntensityController.value;
                      if (intensity <= 0.01) return const SizedBox.shrink();

                      final centerX = _centerXForFractionalIndex(
                        _indicatorController.value,
                        pillWidth,
                      );
                      final lensRadius = _lensDiameter / 2;

                      return Positioned(
                        left: centerX - lensRadius,
                        top: (_pillHeight - _lensDiameter) / 2,
                        width: _lensDiameter,
                        height: _lensDiameter,
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: Transform.scale(
                              scale: 0.80 + 0.20 * intensity,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // Optically magnified icons clipped inside the lens droplet.
                                  ClipOval(
                                    child: BackdropFilter(
                                      filter: ui.ImageFilter.blur(
                                        sigmaX: 1.6,
                                        sigmaY: 1.6,
                                      ),
                                      child: SizedBox(
                                        width: _lensDiameter,
                                        height: _lensDiameter,
                                        child: Stack(
                                          clipBehavior: Clip.hardEdge,
                                          children: [
                                            Positioned(
                                              left: lensRadius - centerX,
                                              top: lensRadius - _pillHeight / 2,
                                              width: pillWidth,
                                              height: _pillHeight,
                                              child: Transform.scale(
                                                scale: 1.0 + 0.28 * intensity,
                                                alignment: Alignment(
                                                  ((centerX / pillWidth) * 2.0) -
                                                      1.0,
                                                  0.0,
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal:
                                                        _horizontalPadding,
                                                  ),
                                                  child: _buildIconRow(
                                                    c: c,
                                                    highlightedIndex:
                                                        _previewIndex ??
                                                            widget.currentIndex,
                                                    interactive: false,
                                                    iconScale: 1.0,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // GLSL FragmentShader chromatic dispersion + specular rim.
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _LiquidLensShaderPainter(
                                        program: _shaderProgram,
                                        strength: intensity,
                                        isDark: isDark,
                                        tintColor: c.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          );

          if (isLiquid) {
            bar = MouseRegion(
              onHover: (event) => _handlePointerMove(
                event.localPosition.dx,
                pillWidth,
                isDrag: false,
              ),
              onExit: (_) => _handleHoverExit(),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (details) => _handlePointerMove(
                  details.localPosition.dx,
                  pillWidth,
                  isDrag: true,
                ),
                onHorizontalDragUpdate: (details) => _handlePointerMove(
                  details.localPosition.dx,
                  pillWidth,
                  isDrag: true,
                ),
                onHorizontalDragEnd: (details) => _handleDragEnd(
                  details.primaryVelocity ?? 0.0,
                  pillWidth,
                ),
                onHorizontalDragCancel: () => _handleDragEnd(0.0, pillWidth),
                child: bar,
              ),
            );
          }

          return bar;
        },
      ),
    );
  }

  Widget _buildIconRow({
    required AppColors c,
    required int highlightedIndex,
    required bool interactive,
    required double iconScale,
  }) {
    return Row(
      children: [
        for (var i = 0; i < widget.items.length; i++)
          Expanded(
            child: _FloatingNavItem(
              item: widget.items[i],
              isSelected: i == highlightedIndex,
              interactive: interactive,
              iconScale: iconScale,
              onTap: () {
                _springToIndex(i);
                widget.onTap(i);
              },
            ),
          ),
      ],
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.item,
    required this.isSelected,
    required this.interactive,
    required this.iconScale,
    required this.onTap,
  });

  final NvBottomNavItem item;
  final bool isSelected;
  final bool interactive;
  final double iconScale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final iconColor = isSelected ? c.primary : c.textSecondary;

    final iconWidget = Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            item.icon,
            size: 24 * iconScale,
            color: iconColor,
            fill: isSelected ? 1.0 : 0.0,
          ),
          if (item.badgeCount != null && item.badgeCount! > 0)
            Positioned(
              top: -3,
              right: -7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: c.primaryFill,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '${item.badgeCount}',
                  style: AppTypography.labelSm.copyWith(
                    color: c.onPrimary,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (!interactive) {
      return SizedBox.expand(child: iconWidget);
    }

    return Semantics(
      selected: isSelected,
      label: item.label,
      button: true,
      child: Tooltip(
        message: item.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: iconWidget,
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidLensShaderPainter extends CustomPainter {
  const _LiquidLensShaderPainter({
    required this.program,
    required this.strength,
    required this.isDark,
    required this.tintColor,
  });

  final ui.FragmentProgram? program;
  final double strength;
  final bool isDark;
  final Color tintColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    if (program != null) {
      try {
        final shader = program!.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, center.dx);
        shader.setFloat(3, center.dy);
        shader.setFloat(4, radius);
        shader.setFloat(5, strength);
        shader.setFloat(6, isDark ? 1.0 : 0.0);
        shader.setFloat(7, tintColor.r);
        shader.setFloat(8, tintColor.g);
        shader.setFloat(9, tintColor.b);
        shader.setFloat(10, tintColor.a);

        canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
        return;
      } catch (_) {
        // Fall through to canvas gradient fallback if runtime shader fails.
      }
    }

    // Graceful Canvas fallback for environments without GLSL RuntimeEffect.
    final rect = Offset.zero & size;
    final fillPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.32, -0.36),
        radius: 0.92,
        colors: <Color>[
          Colors.white.withValues(alpha: (isDark ? 0.24 : 0.45) * strength),
          tintColor.withValues(alpha: 0.08 * strength),
          Colors.white.withValues(alpha: (isDark ? 0.16 : 0.28) * strength),
        ],
        stops: const <double>[0.0, 0.65, 1.0],
      ).createShader(rect);
    canvas.drawCircle(center, radius, fillPaint);

    // Subtle RGB dispersion ring fallback.
    final chromaPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..shader = SweepGradient(
        colors: <Color>[
          const Color(0xFF4CC9F0).withValues(alpha: 0.55 * strength),
          Colors.white.withValues(alpha: 0.72 * strength),
          const Color(0xFFFF8C42).withValues(alpha: 0.50 * strength),
          Colors.white.withValues(alpha: 0.35 * strength),
          const Color(0xFF4CC9F0).withValues(alpha: 0.55 * strength),
        ],
      ).createShader(rect);
    canvas.drawCircle(center, radius - 1.1, chromaPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidLensShaderPainter oldDelegate) {
    return oldDelegate.program != program ||
        oldDelegate.strength != strength ||
        oldDelegate.isDark != isDark ||
        oldDelegate.tintColor != tintColor;
  }
}
