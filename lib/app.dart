import 'package:flutter/material.dart';

import 'package:chesscoach/ui/pages/desktop_shell_page.dart';

class ChessCoachApp extends StatelessWidget {
  const ChessCoachApp({super.key});

  @override
  Widget build(BuildContext context) {
    const forest = Color(0xFF183226);
    const brass = Color(0xFFB88A52);
    const parchment = Color(0xFFF6EBDD);
    const ivory = Color(0xFFFFFCF6);
    const ink = Color(0xFF18201D);

    final base = ThemeData.light(useMaterial3: true);
    return MaterialApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          brightness: Brightness.light,
          primary: forest,
          secondary: brass,
          surface: ivory,
        ),
        scaffoldBackgroundColor: parchment,
        textTheme: base.textTheme
            .copyWith(
              displayLarge: base.textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.8,
              ),
              displayMedium: base.textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.4,
              ),
              titleLarge: base.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
              titleMedium: base.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
              bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5),
            )
            .apply(bodyColor: ink, displayColor: ink),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          color: Colors.white.withValues(alpha: 0.82),
          elevation: 0,
          shadowColor: const Color(0x14121814),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: const BorderSide(color: Color(0x140F1714)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: forest,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: forest,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            side: const BorderSide(color: Color(0x33244230)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          side: BorderSide.none,
          selectedColor: forest.withValues(alpha: 0.14),
          backgroundColor: const Color(0xFFF1E5D2),
          labelStyle: const TextStyle(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        dividerColor: const Color(0x140F1714),
      ),
      home: const DesktopShellPage(),
    );
  }
}
