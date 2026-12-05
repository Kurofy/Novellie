import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../features/onboarding/application/onboarding_providers.dart';
import '../../features/onboarding/presentation/widgets/onboarding_toast_guide.dart';
import '../../features/settings/application/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/widgets.dart';

class ShellScaffold extends ConsumerStatefulWidget {
  const ShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<ShellScaffold> createState() => _ShellScaffoldState();
}

class _ShellScaffoldState extends ConsumerState<ShellScaffold> {
  bool _isNavCollapsed = false;
  double _scrollDeltaAccumulator = 0.0;

  bool _handleScrollNotification(
    ScrollNotification notification,
    bool collapseEnabled,
  ) {
    if (!collapseEnabled) {
      if (_isNavCollapsed) {
        setState(() => _isNavCollapsed = false);
      }
      return false;
    }

    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (notification.metrics.pixels <= 0) {
        if (_isNavCollapsed) {
          setState(() => _isNavCollapsed = false);
        }
        _scrollDeltaAccumulator = 0.0;
        return false;
      }

      if ((delta > 0 && _scrollDeltaAccumulator < 0) ||
          (delta < 0 && _scrollDeltaAccumulator > 0)) {
        _scrollDeltaAccumulator = 0.0;
      }
      _scrollDeltaAccumulator += delta;

      if (_scrollDeltaAccumulator > 18 && !_isNavCollapsed) {
        setState(() => _isNavCollapsed = true);
        _scrollDeltaAccumulator = 0.0;
      } else if (_scrollDeltaAccumulator < -14 && _isNavCollapsed) {
        setState(() => _isNavCollapsed = false);
        _scrollDeltaAccumulator = 0.0;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final onboardingState = ref.watch(onboardingProvider);
    final isTourActive = onboardingState.isActive;
    final collapseEnabled = ref.watch(
      appearanceSettingsProvider.select((s) => s.collapseNavOnScroll),
    );
    final effectiveCollapsed = collapseEnabled && _isNavCollapsed;

    final navItems = <NvBottomNavItem>[
      NvBottomNavItem(
        label: l10n.navHome,
        icon: Symbols.cottage,
      ),
      NvBottomNavItem(
        label: l10n.navNovels,
        icon: Symbols.menu_book,
      ),
      NvBottomNavItem(
        label: l10n.navPlanning,
        icon: Symbols.schema,
      ),
      NvBottomNavItem(
        label: l10n.navTools,
        icon: Symbols.handyman,
      ),
      NvBottomNavItem(
        label: l10n.navAi,
        icon: Symbols.auto_awesome,
      ),
      NvBottomNavItem(
        label: l10n.navMore,
        icon: Symbols.more_horiz,
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) =>
            _handleScrollNotification(notification, collapseEnabled),
        child: Stack(
          children: [
            widget.navigationShell,
            if (isTourActive)
              Positioned.fill(
                child: OnboardingToastGuide(
                  navigationShell: widget.navigationShell,
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: isTourActive
          ? null
          : NvBottomNav(
              currentIndex: widget.navigationShell.currentIndex,
              isCollapsed: effectiveCollapsed,
              onExpand: () => setState(() => _isNavCollapsed = false),
              onTap: (index) {
                if (_isNavCollapsed) {
                  setState(() => _isNavCollapsed = false);
                }
                widget.navigationShell.goBranch(
                  index,
                  initialLocation: index == widget.navigationShell.currentIndex,
                );
              },
              items: navItems,
            ),
    );
  }
}
