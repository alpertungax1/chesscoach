import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart' as material;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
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
    final themeMode = ref.watch(themeModeProvider);
    if (isMobilePlatform) {
      final mobileThemeMode = material.ThemeMode.values.byName(themeMode.name);
      final mobileLightScheme = const material.ColorScheme(
        brightness: material.Brightness.light,
        primary: material.Color(0xFF3FC9BC),
        onPrimary: material.Color(0xFF0F1115),
        secondary: material.Color(0xFF2F5D58),
        onSecondary: material.Color(0xFFF3F3F3),
        error: material.Color(0xFFD86262),
        onError: material.Color(0xFFF3F3F3),
        surface: material.Color(0xFFF4F5F7),
        onSurface: material.Color(0xFF16181C),
      );
      final mobileDarkScheme = const material.ColorScheme(
        brightness: material.Brightness.dark,
        primary: material.Color(0xFF3FC9BC),
        onPrimary: material.Color(0xFF0F1115),
        secondary: material.Color(0xFF2F5D58),
        onSecondary: material.Color(0xFFF3F3F3),
        error: material.Color(0xFFE06464),
        onError: material.Color(0xFFF3F3F3),
        surface: material.Color(0xFF242424),
        onSurface: material.Color(0xFFE4E4E4),
      );
      return material.MaterialApp(
        title: 'ChessCoach',
        debugShowCheckedModeBanner: false,
        themeMode: mobileThemeMode,
        theme: material.ThemeData(
          colorScheme: mobileLightScheme,
          scaffoldBackgroundColor: const material.Color(0xFFF4F5F7),
          canvasColor: const material.Color(0xFFF4F5F7),
          dividerColor: const material.Color(0xFFD6DAE1),
          cardColor: const material.Color(0xFFFFFFFF),
          splashFactory: material.InkRipple.splashFactory,
          splashColor: const material.Color(0x143FC9BC),
          highlightColor: const material.Color(0x0F3FC9BC),
          appBarTheme: const material.AppBarTheme(
            backgroundColor: material.Color(0xFFFFFFFF),
            foregroundColor: material.Color(0xFF16181C),
            elevation: 0,
            surfaceTintColor: material.Colors.transparent,
          ),
          filledButtonTheme: material.FilledButtonThemeData(
            style: material.FilledButton.styleFrom(
              backgroundColor: const material.Color(0xFF3FC9BC),
              foregroundColor: const material.Color(0xFF0F1115),
              shape: material.RoundedRectangleBorder(
                borderRadius: material.BorderRadius.circular(12),
              ),
            ),
          ),
          outlinedButtonTheme: material.OutlinedButtonThemeData(
            style: material.OutlinedButton.styleFrom(
              foregroundColor: const material.Color(0xFF16181C),
              side:
                  const material.BorderSide(color: material.Color(0xFFD6DAE1)),
              shape: material.RoundedRectangleBorder(
                borderRadius: material.BorderRadius.circular(12),
              ),
            ),
          ),
          inputDecorationTheme: material.InputDecorationTheme(
            filled: true,
            fillColor: const material.Color(0xFFFFFFFF),
            border: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFFD6DAE1),
              ),
            ),
            enabledBorder: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFFD6DAE1),
              ),
            ),
            focusedBorder: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFF3FC9BC),
                width: 1.4,
              ),
            ),
          ),
          useMaterial3: true,
        ),
        darkTheme: material.ThemeData(
          colorScheme: mobileDarkScheme,
          scaffoldBackgroundColor: const material.Color(0xFF202020),
          canvasColor: const material.Color(0xFF202020),
          dividerColor: const material.Color(0xFF353535),
          cardColor: const material.Color(0xFF242424),
          splashFactory: material.InkRipple.splashFactory,
          splashColor: const material.Color(0x143FC9BC),
          highlightColor: const material.Color(0x0F3FC9BC),
          appBarTheme: const material.AppBarTheme(
            backgroundColor: material.Color(0xFF1A1A1A),
            foregroundColor: material.Color(0xFFE4E4E4),
            elevation: 0,
            surfaceTintColor: material.Colors.transparent,
          ),
          filledButtonTheme: material.FilledButtonThemeData(
            style: material.FilledButton.styleFrom(
              backgroundColor: const material.Color(0xFF3FC9BC),
              foregroundColor: const material.Color(0xFF0F1115),
              shape: material.RoundedRectangleBorder(
                borderRadius: material.BorderRadius.circular(12),
              ),
            ),
          ),
          outlinedButtonTheme: material.OutlinedButtonThemeData(
            style: material.OutlinedButton.styleFrom(
              foregroundColor: const material.Color(0xFFE4E4E4),
              side:
                  const material.BorderSide(color: material.Color(0xFF404040)),
              backgroundColor: const material.Color(0xFF2A2A2A),
              shape: material.RoundedRectangleBorder(
                borderRadius: material.BorderRadius.circular(12),
              ),
            ),
          ),
          inputDecorationTheme: material.InputDecorationTheme(
            filled: true,
            fillColor: const material.Color(0xFF2A2A2A),
            border: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFF404040),
              ),
            ),
            enabledBorder: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFF404040),
              ),
            ),
            focusedBorder: material.OutlineInputBorder(
              borderRadius: material.BorderRadius.circular(12),
              borderSide: const material.BorderSide(
                color: material.Color(0xFF3FC9BC),
                width: 1.4,
              ),
            ),
          ),
          useMaterial3: true,
        ),
        home: const MobileAuthGatePage(),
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
