import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart' as material;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dynamic_color/dynamic_color.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/theme.dart';
import 'package:chesscoach/ui/pages/auth_gate_page.dart';
import 'package:chesscoach/ui/pages/mobile_auth_gate_page.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';

class ChessCoachApp extends ConsumerWidget {
  const ChessCoachApp({super.key});

  static const _darkBg = fluent.Color(0xFF202020);
  static const _darkSurface = fluent.Color(0xFF2D2D2D);
  static const _darkTextPrimary = fluent.Color(0xFFE4E4E4);
  static const _darkTextSecondary = fluent.Color(0xFF9E9E9E);

  static const _lightBg = fluent.Color(0xFFF4F5F7);
  static const _lightSurface = fluent.Color(0xFFFFFFFF);
  static const _lightTextPrimary = fluent.Color(0xFF16181C);
  static const _lightTextSecondary = fluent.Color(0xFF667085);

  @override
  material.Widget build(material.BuildContext context, WidgetRef ref) {
    ref.watch(themeSettingsBootstrapProvider);
    ref.watch(mobileEngineSettingsBootstrapProvider);
    final themeMode = ref.watch(themeModeProvider);
    ref.listen<fluent.ThemeMode>(themeModeProvider, (previous, next) {
      if (previous == next) {
        return;
      }
      unawaited(
        ref.read(appDatabaseProvider).setThemeModePreference(next.name),
      );
    });
    if (isMobilePlatform) {
      final mobileThemeMode = material.ThemeMode.values.byName(themeMode.name);
      return DynamicColorBuilder(
        builder: (lightDynamic, darkDynamic) {
          return material.MaterialApp(
            title: 'ChessCoach',
            debugShowCheckedModeBanner: false,
            themeMode: mobileThemeMode,
            theme: ChessCoachTheme.light(lightDynamic),
            darkTheme: ChessCoachTheme.dark(darkDynamic),
            home: const MobileAuthGatePage(),
          );
        },
      );
    }

    ref.watch(deviceSyncControllerProvider);
    ref.read(deviceSyncControllerProvider.notifier).ensureDesktopHost();

    return fluent.FluentApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: fluent.FluentThemeData(
        brightness: fluent.Brightness.light,
        accentColor: fluent.Colors.teal,
        scaffoldBackgroundColor: _lightBg,
        cardColor: _lightSurface,
        inactiveColor: _lightTextSecondary,
        navigationPaneTheme: fluent.NavigationPaneThemeData(
          backgroundColor: _lightBg,
          highlightColor: fluent.Colors.teal,
        ),
        typography: const fluent.Typography.raw(
          display: fluent.TextStyle(
            fontSize: 40,
            fontWeight: fluent.FontWeight.w700,
            letterSpacing: -1.0,
            color: _lightTextPrimary,
          ),
          titleLarge: fluent.TextStyle(
            fontSize: 28,
            fontWeight: fluent.FontWeight.w600,
            letterSpacing: -0.4,
            color: _lightTextPrimary,
          ),
          title: fluent.TextStyle(
            fontSize: 22,
            fontWeight: fluent.FontWeight.w600,
            color: _lightTextPrimary,
          ),
          subtitle: fluent.TextStyle(
            fontSize: 18,
            fontWeight: fluent.FontWeight.w600,
            color: _lightTextPrimary,
          ),
          bodyLarge: fluent.TextStyle(
            fontSize: 16,
            fontWeight: fluent.FontWeight.w400,
            height: 1.5,
            color: _lightTextPrimary,
          ),
          bodyStrong: fluent.TextStyle(
            fontSize: 14,
            fontWeight: fluent.FontWeight.w600,
            color: _lightTextPrimary,
          ),
          body: fluent.TextStyle(
            fontSize: 14,
            fontWeight: fluent.FontWeight.w400,
            height: 1.5,
            color: _lightTextPrimary,
          ),
          caption: fluent.TextStyle(
            fontSize: 12,
            fontWeight: fluent.FontWeight.w400,
            color: _lightTextSecondary,
          ),
        ),
      ),
      darkTheme: fluent.FluentThemeData(
        brightness: fluent.Brightness.dark,
        accentColor: fluent.Colors.teal,
        scaffoldBackgroundColor: _darkBg,
        cardColor: _darkSurface,
        inactiveColor: _darkTextSecondary,
        navigationPaneTheme: fluent.NavigationPaneThemeData(
          backgroundColor: _darkBg,
          highlightColor: fluent.Colors.teal,
        ),
        typography: const fluent.Typography.raw(
          display: fluent.TextStyle(
              fontSize: 40,
              fontWeight: fluent.FontWeight.w700,
              letterSpacing: -1.0,
              color: _darkTextPrimary),
          titleLarge: fluent.TextStyle(
              fontSize: 28,
              fontWeight: fluent.FontWeight.w600,
              letterSpacing: -0.4,
              color: _darkTextPrimary),
          title: fluent.TextStyle(
              fontSize: 22,
              fontWeight: fluent.FontWeight.w600,
              color: _darkTextPrimary),
          subtitle: fluent.TextStyle(
              fontSize: 18,
              fontWeight: fluent.FontWeight.w600,
              color: _darkTextPrimary),
          bodyLarge: fluent.TextStyle(
              fontSize: 16,
              fontWeight: fluent.FontWeight.w400,
              height: 1.5,
              color: _darkTextPrimary),
          bodyStrong: fluent.TextStyle(
              fontSize: 14,
              fontWeight: fluent.FontWeight.w600,
              color: _darkTextPrimary),
          body: fluent.TextStyle(
              fontSize: 14,
              fontWeight: fluent.FontWeight.w400,
              height: 1.5,
              color: _darkTextPrimary),
          caption: fluent.TextStyle(
              fontSize: 12,
              fontWeight: fluent.FontWeight.w400,
              color: _darkTextSecondary),
        ),
      ),
      home: const AuthGatePage(),
    );
  }
}
