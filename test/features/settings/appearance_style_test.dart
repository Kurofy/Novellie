import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:novellie/core/theme/theme.dart';
import 'package:novellie/features/settings/application/settings_providers.dart';
import 'package:novellie/features/settings/presentation/screens/appearance_style_screen.dart';
import 'package:novellie/l10n/app_localizations.dart';
import 'package:novellie/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AppAppearanceSettings & Persistence', () {
    test('serializes and restores all appearance fields', () {
      const settings = AppAppearanceSettings(
        visualStyle: VisualStyle.liquidGlass,
        themeMode: ThemeMode.dark,
        collapseNavOnScroll: true,
        seedColor: Color(0xFF7A3E9D),
        presetColor: null,
        paletteStyle: PaletteStyle.vibrant,
        contrastLevel: ContrastLevel.high,
      );

      final restored = AppAppearanceSettings.fromJson(settings.toJson());
      expect(restored, equals(settings));
      expect(restored.isCustomColor, isTrue);
    });

    test('AppearanceSettingsNotifier persists changes to SharedPreferences',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appearanceSettingsProvider.notifier);
      await notifier.setVisualStyle(VisualStyle.blur);
      await notifier.setCollapseNavOnScroll(true);
      await notifier.setPaletteStyle(PaletteStyle.tonal);
      await notifier.setContrastLevel(ContrastLevel.medium);
      await notifier.setCustomColor(const Color(0xFFCC4422));

      final reloaded = AppearanceSettingsNotifier(prefs);
      expect(reloaded.state.visualStyle, VisualStyle.blur);
      expect(reloaded.state.collapseNavOnScroll, isTrue);
      expect(reloaded.state.paletteStyle, PaletteStyle.tonal);
      expect(reloaded.state.contrastLevel, ContrastLevel.medium);
      expect(reloaded.state.isCustomColor, isTrue);
      expect(reloaded.state.seedColor.toARGB32(), 0xFFCC4422);
    });

    test('buildTheme produces AppVisualStyleExtension and distinct palettes', () {
      const highMono = AppAppearanceSettings(
        visualStyle: VisualStyle.liquidGlass,
        paletteStyle: PaletteStyle.monochrome,
        contrastLevel: ContrastLevel.high,
      );
      final theme = buildTheme(Brightness.dark, AppThemeColor.ocean, highMono);
      final ext = theme.extension<AppVisualStyleExtension>()!;
      final colors = theme.extension<AppColors>()!;

      expect(ext.visualStyle, VisualStyle.liquidGlass);
      expect(ext.paletteStyle, PaletteStyle.monochrome);
      expect(ext.contrastLevel, ContrastLevel.high);
      expect(colors.textPrimary, const Color(0xFFFFFFFF));
    });
  });

  group('AdaptiveGlassContainer & Floating Pill NvBottomNav', () {
    testWidgets('AdaptiveGlassContainer omits GlassContainer in Solid mode and uses it in Blur/Liquid Glass',
        (tester) async {
      Widget buildBox(VisualStyle style) {
        return MaterialApp(
          theme: buildTheme(
            Brightness.dark,
            AppThemeColor.ocean,
            AppAppearanceSettings(visualStyle: style),
          ),
          home: const Scaffold(
            body: AdaptiveGlassContainer(
              child: SizedBox(width: 120, height: 60),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildBox(VisualStyle.solid));
      await tester.pumpAndSettle();
      expect(find.byType(GlassContainer), findsNothing);

      await tester.pumpWidget(buildBox(VisualStyle.blur));
      await tester.pumpAndSettle();
      expect(find.byType(GlassContainer), findsOneWidget);

      await tester.pumpWidget(buildBox(VisualStyle.liquidGlass));
      await tester.pumpAndSettle();
      expect(find.byType(GlassContainer), findsOneWidget);
    });

    testWidgets('NvBottomNav collapses into circle and expands on tap',
        (tester) async {
      var expandedCalled = false;
      var tappedIndex = -1;
      const items = <NvBottomNavItem>[
        NvBottomNavItem(label: 'Home', icon: Symbols.cottage),
        NvBottomNavItem(label: 'Novels', icon: Symbols.menu_book),
        NvBottomNavItem(label: 'More', icon: Symbols.more_horiz),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(
            Brightness.dark,
            AppThemeColor.ocean,
            const AppAppearanceSettings(visualStyle: VisualStyle.liquidGlass),
          ),
          home: Scaffold(
            bottomNavigationBar: NvBottomNav(
              currentIndex: 0,
              items: items,
              isCollapsed: false,
              onTap: (i) => tappedIndex = i,
              onExpand: () => expandedCalled = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Symbols.menu_book).first);
      await tester.pumpAndSettle();
      expect(tappedIndex, 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(
            Brightness.dark,
            AppThemeColor.ocean,
            const AppAppearanceSettings(visualStyle: VisualStyle.liquidGlass),
          ),
          home: Scaffold(
            bottomNavigationBar: NvBottomNav(
              currentIndex: 1,
              items: items,
              isCollapsed: true,
              onTap: (i) => tappedIndex = i,
              onExpand: () => expandedCalled = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('nv_nav_collapsed')));
      expect(expandedCalled, isTrue);
    });
  });

  group('AppearanceStyleScreen UI', () {
    testWidgets('switches visual style and collapse toggle live', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              final appearance = ref.watch(appearanceSettingsProvider);
              return MaterialApp(
                theme: buildTheme(Brightness.light, AppThemeColor.ocean, appearance),
                darkTheme: buildTheme(Brightness.dark, AppThemeColor.ocean, appearance),
                themeMode: appearance.themeMode,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const AppearanceStyleScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Appearance & Style'), findsOneWidget);
      expect(find.text('Solid'), findsOneWidget);
      expect(find.text('Blur'), findsOneWidget);
      expect(find.text('Liquid Glass'), findsOneWidget);

      await tester.tap(find.text('Liquid Glass'));
      await tester.pumpAndSettle();
      expect(
        find.text('Drag or hover across the bar to test the liquid lens'),
        findsOneWidget,
      );

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      final saved = AppearanceSettingsNotifier(prefs).state;
      expect(saved.visualStyle, VisualStyle.liquidGlass);
      expect(saved.collapseNavOnScroll, isTrue);
    });
  });
}
