import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:novellie/core/theme/theme.dart';
import 'package:novellie/shared/widgets/widgets.dart';

void main() {
  group('Antigravity Theme & Font Defaults', () {
    test('defaults to dark mode, liquid glass, and Inter typography', () {
      const defaults = AppAppearanceSettings();
      expect(defaults.themeMode, ThemeMode.dark);
      expect(defaults.visualStyle, VisualStyle.liquidGlass);
      expect(defaults.seedColor, const Color(0xFF2563EB));

      final darkTheme = buildTheme(Brightness.dark);
      expect(darkTheme.textTheme.bodyMedium?.fontFamily, 'Inter');
      expect(AppTypography.screenTitle.fontFamily, 'Inter');
    });
  });

  group('NvBottomNav Inset & Hover', () {
    testWidgets('extendBody shell populates body padding above floating nav bar',
        (tester) async {
      double? bodyBottomPadding;
      double? scrollPadding;
      const items = <NvBottomNavItem>[
        NvBottomNavItem(label: 'Home', icon: Symbols.cottage),
        NvBottomNavItem(label: 'Novels', icon: Symbols.menu_book),
        NvBottomNavItem(label: 'Tools', icon: Symbols.handyman),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: Scaffold(
            extendBody: true,
            body: Builder(
              builder: (context) {
                bodyBottomPadding = MediaQuery.paddingOf(context).bottom;
                scrollPadding = NvBottomNav.scrollBottomPadding(context);
                return const SizedBox.expand();
              },
            ),
            bottomNavigationBar: NvBottomNav(
              currentIndex: 0,
              items: items,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        bodyBottomPadding,
        greaterThanOrEqualTo(NvBottomNav.barHeight + NvBottomNav.bottomMargin),
      );
      expect(scrollPadding, greaterThan(bodyBottomPadding!));
    });

    testWidgets('hovering nav bar activates hover bubble smoothly without errors',
        (tester) async {
      var tapped = -1;
      const items = <NvBottomNavItem>[
        NvBottomNavItem(label: 'Home', icon: Symbols.cottage),
        NvBottomNavItem(label: 'Novels', icon: Symbols.menu_book),
        NvBottomNavItem(label: 'Tools', icon: Symbols.handyman),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: Scaffold(
            bottomNavigationBar: NvBottomNav(
              currentIndex: 0,
              items: items,
              onTap: (i) => tapped = i,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final barRect = tester.getRect(
        find.byKey(const ValueKey<String>('nv_nav_expanded')),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: barRect.center);
      await tester.pump();
      await gesture.moveTo(Offset(barRect.right - 24, barRect.center.dy));
      await tester.pump(const Duration(milliseconds: 200));

      final opacityWidget = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity).first,
      );
      expect(opacityWidget.opacity, 1.0);

      await gesture.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 200));
      final hiddenOpacity = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity).first,
      );
      expect(hiddenOpacity.opacity, 0.0);

      await tester.tap(find.byIcon(Symbols.handyman).first);
      await tester.pumpAndSettle();
      expect(tapped, 2);
    });
  });
}
