import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../core/theme/theme.dart';
import '../features/settings/application/settings_providers.dart';
import '../l10n/app_localizations.dart';
import 'router/app_router.dart';

class NovellieApp extends ConsumerWidget {
  const NovellieApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final themeColor = ref.watch(themeColorProvider);
    final appearance = ref.watch(appearanceSettingsProvider);
    final currentLocale = ref.watch(currentLocaleProvider);

    final effectiveAppearance = appearance.copyWith(
      themeMode: themeMode,
      presetColor: appearance.isCustomColor ? null : themeColor,
      seedColor: appearance.isCustomColor
          ? appearance.seedColor
          : themeColor.previewColor,
    );

    return LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      theme: const GlassThemeData.ios27(),
      child: MaterialApp.router(
        title: 'Novellie',
        debugShowCheckedModeBanner: false,
        routerConfig: appRouter,
        theme: buildTheme(Brightness.light, themeColor, effectiveAppearance),
        darkTheme: buildTheme(Brightness.dark, themeColor, effectiveAppearance),
        themeMode: effectiveAppearance.themeMode,
        locale: currentLocale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}
