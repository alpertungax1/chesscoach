import 'package:flutter/material.dart';

import 'package:chesscoach/ui/pages/desktop_shell_page.dart';

class ChessCoachApp extends StatelessWidget {
  const ChessCoachApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF3B82F6); // Blue 500
    const secondary = Color(0xFF8B5CF6); // Violet 500
    const tertiary = Color(0xFF10B981); // Emerald 500
    const onPrimary = Colors.white;
    const background = Color(0xFF0B1121); // Very Dark Navy (Slate 950)
    const surface = Color(0xFF1E293B); // Slate 800 - Cards/Menus
    const surfaceTint = Color(0xFF2E4156);
    const ink = Color(0xFFF8FAFC); // Slate 50
    const mutedInk = Color(0xFF94A3B8); // Slate 400
    const divider = Color(0xFF334155); // Slate 700

    final base = ThemeData.dark(useMaterial3: true);
    return MaterialApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
          primary: primary,
          secondary: secondary,
          tertiary: tertiary,
          onPrimary: onPrimary,
          surface: surface,
          surfaceTint: surfaceTint,
        ),
        scaffoldBackgroundColor: background,
        textTheme: base.textTheme
            .copyWith(
              displayLarge: base.textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                color: ink,
              ),
              displayMedium: base.textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
                color: ink,
              ),
              titleLarge: base.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                color: ink,
              ),
              titleMedium: base.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: ink,
              ),
              titleSmall: base.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: ink,
              ),
              bodyLarge: base.textTheme.bodyLarge?.copyWith(
                height: 1.6,
                color: mutedInk,
              ),
              bodyMedium: base.textTheme.bodyMedium?.copyWith(
                height: 1.6,
                color: mutedInk,
              ),
              bodySmall: base.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: mutedInk.withValues(alpha: 0.8),
              ),
            )
            .apply(bodyColor: mutedInk, displayColor: ink),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: ink),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shadowColor: const Color(0x33000000), // Soft dark shadow
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: divider, width: 1),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            foregroundColor: onPrimary,
            backgroundColor: primary,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: ink,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            side: const BorderSide(color: divider, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          side: const BorderSide(color: divider),
          selectedColor: primary.withValues(alpha: 0.2),
          backgroundColor: surfaceTint.withValues(alpha: 0.2),
          labelStyle: const TextStyle(
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surface,
          indicatorColor: primary.withValues(alpha: 0.2),
          elevation: 8,
          shadowColor: const Color(0x66000000),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.bold : FontWeight.w600,
              color: states.contains(WidgetState.selected) ? primary : mutedInk,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? primary : mutedInk,
            ),
          ),
        ),
        dividerColor: divider,
      ),
      home: const DesktopShellPage(),
    );
  }
}
