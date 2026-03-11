import 'package:flutter/material.dart';

import 'package:chesscoach/ui/pages/my_home_page.dart';

class ChessCoachApp extends StatelessWidget {
  const ChessCoachApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1B4332);
    return MaterialApp(
      title: 'ChessCoach',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF2E8CF),
        cardTheme: CardThemeData(
          color: Colors.white.withValues(alpha: 0.92),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0x14000000)),
          ),
        ),
      ),
      home: const MyHomePage(),
    );
  }
}

