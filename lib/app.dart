import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/ui/pages/auth_gate_page.dart';

class ChessCoachApp extends ConsumerWidget {
  const ChessCoachApp({super.key});

  static const _darkBg = Color(0xFF202020);
  static const _darkSurface = Color(0xFF2D2D2D);
  static const _darkTextPrimary = Color(0xFFE4E4E4);
  static const _darkTextSecondary = Color(0xFF9E9E9E);

  static const _lightBg = Color(0xFFF4F5F7);
  static const _lightSurface = Color(0xFFFFFFFF);
  static const _lightTextPrimary = Color(0xFF16181C);
  static const _lightTextSecondary = Color(0xFF667085);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return FluentApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: FluentThemeData(
        brightness: Brightness.light,
        accentColor: Colors.teal,
        scaffoldBackgroundColor: _lightBg,
        cardColor: _lightSurface,
        inactiveColor: _lightTextSecondary,
        navigationPaneTheme: NavigationPaneThemeData(
          backgroundColor: _lightBg,
          highlightColor: Colors.teal,
        ),
        typography: const Typography.raw(
          display: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.0,
            color: _lightTextPrimary,
          ),
          titleLarge: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: _lightTextPrimary,
          ),
          title: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: _lightTextPrimary,
          ),
          subtitle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: _lightTextPrimary,
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.5,
            color: _lightTextPrimary,
          ),
          bodyStrong: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _lightTextPrimary,
          ),
          body: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.5,
            color: _lightTextPrimary,
          ),
          caption: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: _lightTextSecondary,
          ),
        ),
      ),
      darkTheme: FluentThemeData(
        brightness: Brightness.dark,
        accentColor: Colors.teal,
        scaffoldBackgroundColor: _darkBg,
        cardColor: _darkSurface,
        inactiveColor: _darkTextSecondary,
        navigationPaneTheme: NavigationPaneThemeData(
          backgroundColor: _darkBg,
          highlightColor: Colors.teal,
        ),
        typography: const Typography.raw(
          display: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.0,
              color: _darkTextPrimary),
          titleLarge: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: _darkTextPrimary),
          title: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: _darkTextPrimary),
          subtitle: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _darkTextPrimary),
          bodyLarge: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: _darkTextPrimary),
          bodyStrong: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _darkTextPrimary),
          body: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: _darkTextPrimary),
          caption: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: _darkTextSecondary),
        ),
      ),
      home: const AuthGatePage(),
    );
  }
}
