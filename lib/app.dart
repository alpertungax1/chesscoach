import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/ui/pages/auth_gate_page.dart';

class ChessCoachApp extends ConsumerWidget {
  const ChessCoachApp({super.key});

  // ── Windows 11 Mica Dark renk paleti ──
  static const _bgMica = Color(0xFF202020); // Mica Dark arka plan
  static const _bgSurface = Color(0xFF2D2D2D); // Kart / yüzey
  static const _textPrimary = Color(0xFFE4E4E4); // Ana metin
  static const _textSecondary = Color(0xFF9E9E9E); // İkincil metin

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FluentApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: FluentThemeData(
        brightness: Brightness.dark,
        accentColor: Colors.teal,
        scaffoldBackgroundColor: _bgMica,
        cardColor: _bgSurface,
        inactiveColor: _textSecondary,
        navigationPaneTheme: NavigationPaneThemeData(
          backgroundColor: _bgMica,
          highlightColor: Colors.teal,
        ),
        typography: const Typography.raw(
          display: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.0,
              color: _textPrimary),
          titleLarge: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: _textPrimary),
          title: TextStyle(
              fontSize: 22, fontWeight: FontWeight.w600, color: _textPrimary),
          subtitle: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w600, color: _textPrimary),
          bodyLarge: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: _textPrimary),
          bodyStrong: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary),
          body: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: _textPrimary),
          caption: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w400, color: _textSecondary),
        ),
      ),
      home: const AuthGatePage(),
    );
  }
}
