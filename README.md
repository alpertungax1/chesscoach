# ChessCoach

An offline-first, cross-platform Flutter chess analysis and coaching application powered by Stockfish and a pure-Dart native ChessBase database importer.

## Key Features

- **PGN Import:** Import and analyze full chess games with `dartchess` and `chessground`.
- **Native ChessBase Import (`.cbh` + `.cbg` and `.cbv`):** Pure-Dart parser with zero Python or external binary dependencies.
- **Stockfish Engine Analysis:** Cross-platform Stockfish integration with `MultiPV 3` candidate lines, evaluation, and Centipawn Loss (CPL) tracking.
- **Opening Recognition & Mistake Tagging:** Identifies openings locally and classifies blunders, mistakes, and inaccuracies.
- **Local Coaching Summary & History:** Generates structured local coaching feedback backed by Drift (SQLite).
- **Interactive Board & Replay Controls:** Play/pause, `0.5x–3x` playback speed, ply slider, mouse-wheel and keyboard navigation, last-move arrow, coordinates, and board orientation toggle.

## Native ChessBase Import (Verified at 1M+ Games)

`.cbh` + `.cbg` databases and `.cbv` archives are decoded natively in pure Dart without Python, `python-chess`, `pip`, or `CBase16.exe`. Mainlines and variations are exported to PGN with player, tournament, and site metadata, custom starting positions, and Chess960 header support. Technical details: [docs/CHESSBASE-NATIVE-IMPORT.md](docs/CHESSBASE-NATIVE-IMPORT.md).

Full benchmark on `Database2022` (1,010,341 games): **1,010,341 / 1,010,341 games**, **93,113,930 plies**, **0 recoveries**, **100% full record consumption**. Verification report: [docs/chessbase-verification-database2022.json](docs/chessbase-verification-database2022.json).

CLI verification:

```powershell
dart run tool/chessbase_verify.dart "C:\...\Bases\Database2022" --json
```

## AI Coaching Roadmap (Grok Integration)

- **Grok API Natural-Language Coach:** Translate Stockfish MultiPV lines, CPL drops, and tactical motifs into clear, rating-aware coaching explanations.
- **Interactive Voice Review:** Hands-free post-game coaching and position Q&A powered by Grok Voice.
- **Cross-Game Weakness Profiling:** Combine Drift SQLite history and large ChessBase imports to surface recurring opening and tactical blind spots.

## Board, Replay, and Database Reliability

Both board surfaces share a single `ReplayBar` component that measures remaining layout space rather than estimating bar height. Playback speeds, keyboard shortcuts, mouse-wheel/variation behavior, and the root cause/fix for `database is locked` errors are documented in [docs/BOARD-REPLAY.md](docs/BOARD-REPLAY.md).

- **Single-instance enforcement:** Only one `chesscoach.exe` instance runs at a time; launching a second instance focuses the existing window.
- **SQLite resilience:** Opened with `busy_timeout = 5000` and WAL mode whenever supported.
- **Known limits:** `.cba` annotations are extracted as plain text only (not bound to individual moves); `.cbj/.cbtt/.cko` fields are not decoded; Chess960 header handling is statically verified without a real Chess960 game in the sample database.

## Getting Started

1. Install the Flutter SDK.
2. Fetch dependencies:
   ```powershell
   flutter pub get
   ```
3. Place the platform Stockfish binary under `stockfish/` (Windows expected path: `stockfish/stockfish-windows-x86-64-avx2.exe`).
4. Run the application:
   ```powershell
   flutter run -d windows
   ```
5. Run tests and static analysis:
   ```powershell
   flutter test
   flutter analyze
   ```

## Windows Notes

- `flutter build windows` and `flutter run -d windows` require symlink support for plugins; enable **Windows Developer Mode** if needed.
