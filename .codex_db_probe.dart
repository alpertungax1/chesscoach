import 'package:chesscoach/data/database/app_database.dart';

Future<void> main() async {
  final db = AppDatabase();
  await db.init();
  final profile = await db.currentProfile();
  final recent = await db.recentGames();
  final lichess = await db.recentLichessGames();
  final chesscom = await db.recentChessComGames();
  print('PROFILE=${profile?.displayName} user=${profile?.username}');
  print('RECENT=${recent.length}');
  for (final game in recent.take(10)) {
    print('GAME=${game.id}|${game.title}|${game.headers['Event'] ?? '-'}|${game.createdAt}');
  }
  print('LICHESS=${lichess.length}');
  print('CHESSCOM=${chesscom.length}');
}
