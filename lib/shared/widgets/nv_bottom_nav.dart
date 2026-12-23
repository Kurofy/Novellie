import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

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

/// Floating pill navigation bar backed by `liquid_glass_widgets` [GlassTabBar]
/// with an animated hover bubble effect and solid matte fallback.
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

  /// Fixed height of the floating navigation pill itself (excluding safe area).
  static const double barHeight = 62.0;

  /// Bottom margin between the floating pill and the device bottom safe area.
  static const double bottomMargin = 12.0;

  /// Computes safe scroll bottom padding so list content clears the floating
  /// bottom navigation bar (and optional FAB) on every screen inside the shell.
  static double scrollBottomPadding(
    BuildContext context, {
    double base = AppSpacing.xl,
    double extra = 0.0,
  }) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return math.max(base, inset + AppSpacing.lg) + extra;
  }

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NvBottomNavItem> items;
  final bool isCollapsed;
  final VoidCallback? onExpand;
  final VisualStyle? visualStyleOverride;

  @override
  State<NvBottomNav> createState() => _NvBottomNavState();
}

class _NvBottomNavState extends State<NvBottomNav> {
  static const double _maxPillWidth = 500.0;
  static const double _collapsedSize = 58.0;
  int? _hoveredIndex;
  bool _isCollapsedHovered = false;

  int? _indexForX(double localX, double width) {
    final count = widget.items.length;
    if (count == 0 || width <= 0) return null;
    final slotWidth = width / count;
    return (localX / slotWidth).floor().clamp(0, count - 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = widget.visualStyleOverride ?? context.visualStyle;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final activeItem = widget.items.isNotEmpty
        ? widget.items[widget.currentIndex.clamp(0, widget.items.length - 1)]
        : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        bottomPadding + NvBottomNav.bottomMargin,
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return ScaleTransition(
              scale: Tween<double>(begin: 0.88, end: 1.0).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: widget.isCollapsed && activeItem != null
              ? _buildCollapsedCircle(context, c, activeItem, style, reduceMotion)
              : _buildExpandedBar(context, c, isDark, style, reduceMotion),
        ),
      ),
    );
  }

  Widget _buildCollapsedCircle(
    BuildContext context,
    AppColors c,
    NvBottomNavItem activeItem,
    VisualStyle style,
    bool reduceMotion,
  ) {
    return Semantics(
      key: const ValueKey<String>('nv_nav_collapsed'),
      button: true,
      label: '${activeItem.label}, expand navigation bar',
      child: Tooltip(
        message: activeItem.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isCollapsedHovered = true),
          onExit: (_) => setState(() => _isCollapsedHovered = false),
          child: GestureDetector(
            onTap: widget.onExpand,
            child: AnimatedScale(
              scale: _isCollapsedHovered && !reduceMotion ? 1.06 : 1.0,
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: SizedBox(
                width: _collapsedSize,
                height: _collapsedSize,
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
        ),
      ),
    );
  }

  Widget _buildExpandedBar(
    BuildContext context,
    AppColors c,
    bool isDark,
    VisualStyle style,
    bool reduceMotion,
  ) {
    final isSolid = style == VisualStyle.solid;
    final isLiquid = style == VisualStyle.liquidGlass;

    return ConstrainedBox(
      key: const ValueKey<String>('nv_nav_expanded'),
      constraints: const BoxConstraints(maxWidth: _maxPillWidth),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barWidth = constraints.maxWidth;
          final count = widget.items.isEmpty ? 1 : widget.items.length;
          final slotWidth = barWidth / count;
          final hoverCircleSize = (slotWidth - 8).clamp(42.0, 50.0);

          final barWidget = isSolid
              ? _buildSolidBar(c, isDark, barWidth, slotWidth, reduceMotion)
              : _buildLiquidGlassBar(c, isDark, isLiquid);

          return MouseRegion(
            onHover: (event) {
              final next = _indexForX(event.localPosition.dx, barWidth);
              if (next != _hoveredIndex) {
                setState(() => _hoveredIndex = next);
              }
            },
            onExit: (_) {
              if (_hoveredIndex != null) {
                setState(() => _hoveredIndex = null);
              }
            },
            child: SizedBox(
              height: NvBottomNav.barHeight,
              width: barWidth,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: barWidget),
                  if (!isSolid)
                    _buildHoverBubbleOverlay(
                      c: c,
                      isDark: isDark,
                      slotWidth: slotWidth,
                      circleSize: hoverCircleSize,
                      reduceMotion: reduceMotion,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHoverBubbleOverlay({
    required AppColors c,
    required bool isDark,
    required double slotWidth,
    required double circleSize,
    required bool reduceMotion,
  }) {
    final hovered = _hoveredIndex;
    final showBubble = hovered != null;
    final targetIndex = hovered ?? widget.currentIndex.clamp(0, widget.items.length - 1);
    final left = (targetIndex + 0.5) * slotWidth - circleSize / 2;
    final animDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return AnimatedPositioned(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      left: left,
      top: (NvBottomNav.barHeight - circleSize) / 2,
      width: circleSize,
      height: circleSize,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: showBubble ? 1.0 : 0.0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 140),
          child: AnimatedScale(
            scale: showBubble ? 1.04 : 0.78,
            duration: animDuration,
            curve: Curves.easeOutCubic,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.primary.withValues(alpha: isDark ? 0.14 : 0.10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.34 : 0.72),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.primary.withValues(alpha: isDark ? 0.22 : 0.12),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiquidGlassBar(AppColors c, bool isDark, bool isLiquid) {
    final preset = isDark
        ? LiquidGlassSettings.ios27Dark
        : LiquidGlassSettings.ios27Light;
    final settings = preset.copyWith(
      glassColor: c.surface.withValues(
        alpha: isLiquid ? (isDark ? 0.44 : 0.58) : (isDark ? 0.70 : 0.80),
      ),
      blur: isLiquid ? 18.0 : 14.0,
    );

    final tabs = <GlassTab>[
      for (var i = 0; i < widget.items.length; i++)
        GlassTab(
          icon: _NavTabIcon(
            item: widget.items[i],
            selected: false,
            accentColor: c.primaryFill,
            onAccentColor: c.onPrimary,
          ),
          activeIcon: _NavTabIcon(
            item: widget.items[i],
            selected: true,
            accentColor: c.primaryFill,
            onAccentColor: c.onPrimary,
          ),
          semanticLabel: widget.items[i].label,
        ),
    ];

    return GlassTabBar.bottom(
      tabs: tabs,
      selectedIndex: widget.currentIndex.clamp(0, widget.items.length - 1),
      onTabSelected: widget.onTap,
      horizontalPadding: 0,
      verticalPadding: 0,
      barHeight: NvBottomNav.barHeight,
      iconLabelSpacing: 0,
      iconSize: 24,
      settings: settings,
      quality: isLiquid ? GlassQuality.premium : GlassQuality.standard,
      maskingQuality: isLiquid ? MaskingQuality.high : MaskingQuality.off,
      interactionBehavior: isLiquid
          ? GlassInteractionBehavior.full
          : GlassInteractionBehavior.glowOnly,
      selectedIconColor: c.primary,
      unselectedIconColor: c.textSecondary,
      indicatorColor: c.primary.withValues(alpha: isDark ? 0.22 : 0.14),
      indicatorPinchStrength: isLiquid ? 0.42 : 0.15,
      pressScale: isLiquid ? 1.05 : 1.02,
    );
  }

  Widget _buildSolidBar(
    AppColors c,
    bool isDark,
    double barWidth,
    double slotWidth,
    bool reduceMotion,
  ) {
    final activeIdx = _hoveredIndex ?? widget.currentIndex.clamp(0, widget.items.length - 1);
    final circleSize = (slotWidth - 8).clamp(42.0, 50.0);
    final left = (activeIdx + 0.5) * slotWidth - circleSize / 2;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: c.outlineVariant.withValues(alpha: isDark ? 0.65 : 0.55),
          width: 1.0,
        ),
        boxShadow: AppShadows.resolve(context, AppShadows.card),
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            left: left,
            top: (NvBottomNav.barHeight - circleSize) / 2,
            width: circleSize,
            height: circleSize,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.primarySoft,
                  border: Border.all(
                    color: c.primary.withValues(alpha: 0.28),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < widget.items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == widget.currentIndex,
                    button: true,
                    label: widget.items[i].label,
                    child: Tooltip(
                      message: widget.items[i].label,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => widget.onTap(i),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            child: Center(
                              child: Icon(
                                widget.items[i].icon,
                                size: 24,
                                color: i == widget.currentIndex || i == _hoveredIndex
                                    ? c.primary
                                    : c.textSecondary,
                                fill: i == widget.currentIndex ? 1.0 : 0.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavTabIcon extends StatelessWidget {
  const _NavTabIcon({
    required this.item,
    required this.selected,
    required this.accentColor,
    required this.onAccentColor,
  });

  final NvBottomNavItem item;
  final bool selected;
  final Color accentColor;
  final Color onAccentColor;

  @override
  Widget build(BuildContext context) {
    final badgeCount = item.badgeCount;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          item.icon,
          size: 24,
          fill: selected ? 1.0 : 0.0,
        ),
        if (badgeCount != null && badgeCount > 0)
          Positioned(
            top: -4,
            right: -7,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '$badgeCount',
                style: AppTypography.labelSm.copyWith(
                  color: onAccentColor,
                  fontSize: 10,
                  height: 1.0,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
