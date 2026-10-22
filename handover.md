# ChessCoach Handover

This document is intended to help another AI or developer continue the project with minimal ramp-up time. It summarizes what the project is, what has already been built, what is currently fragile, and what should be done next.

## 1. Project Summary

ChessCoach is a Flutter-based chess analysis and training application. It is no longer just a desktop MVP. It now spans Windows and Android, and includes user profiles, puzzle flows, game analysis, live broadcasts, device sync, and a growing training-data library.

Core goals:

- analyze the user's games on desktop and mobile
- provide coaching across opening, middlegame, endgame, and puzzle workflows
- sync user data across desktop and mobile devices
- connect the training-data library to real coaching and analysis flows
- gradually evolve toward a persistent hybrid AI analysis system

## 2. Stack

- Flutter
- Riverpod
- Drift / SQLite
- `chessground`
- `dartchess`
- `stockfish`
- `google_sign_in`
- `flex_color_scheme`
- `google_fonts`
- `dynamic_color`

Key code areas:

- `lib/application/providers.dart`
- `lib/application/controllers/analysis_controller.dart`
- `lib/application/state/analysis_state.dart`
- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`
- `lib/domain/models/analysis_models.dart`
- `lib/domain/services/`
- `lib/ui/pages/`
- `lib/theme.dart`

## 3. Major Completed Work

### 3.1 Core analysis pipeline

- PGN import
- Stockfish analysis
- opening detection
- move annotation / centipawn-loss labeling
- analysis summary and coaching output
- local analysis-history persistence in SQLite

### 3.2 Mobile version rebuild

The mobile UI was heavily reworked after an early rough version.

Completed improvements:

- premium mobile theme direction
- bottom navigation fixes
- mobile redesign for Desk / Analysis / Coach / Games / Puzzle / Settings
- removal of oversized top sections where possible
- more professional card and panel styling
- light / dark theme switching
- multiple fixes for dark surfaces remaining in light mode

### 3.3 Google sign-in and profile system

- Google sign-in flow added
- profile session / remember-me flow added
- `google_oauth_client.json` is used
- profile data is now connected to dashboard, analysis, and related features

### 3.4 Desktop + mobile sync

- desktop sync host behavior added
- mobile device can connect to the desktop profile-sync endpoint
- game and related data synchronization infrastructure was added

### 3.5 Cloud import flows

- Lichess import
- Chess.com import
- username-based import
- safer behavior for empty usernames
- filter and batch-analysis flows for imported games

### 3.6 Games page improvements

- pagination
- bulk selection
- page-level and broad multi-select behavior
- batch analysis
- mobile selection improvements
- PGN / CBH open flows

### 3.7 Manual game creation

- manual board-entry flow on desktop and mobile
- metadata fields for white / black names, tournament, etc.
- empty optional fields no longer break the flow
- save-button logic was added so unsaved manual games should not persist
- multiple bugs in manual save / analysis flow were fixed

### 3.8 Board improvements

- board flip added across multiple screens
- mobile analysis board became more integrated into the analysis screen
- visible terminology started moving from `ply` to `hamle`

### 3.9 Puzzle system

- GM puzzle flow improved
- puzzle rating connected to profile
- Online / Lichess puzzle tab added
- grouped official-style theme tabs for Lichess puzzle themes
- some mobile layout issues on the puzzle page were fixed

### 3.10 Live events and broadcasts

- live-event cards added to the mobile Desk page
- Lichess-broadcast live board viewer added
- card colors and logo styling improved
- mobile broadcast loading and round-PGN fallback were fixed

### 3.11 Training-data library

The `training_data` structure was expanded and simplified.

Important structure:

- `training_data/shared`
- `training_data/users`
- `training_data/shared/master_commentaries`

This library is meant to store:

- openings
- middlegame resources
- endgames
- tactics
- coaching-style material
- player profiles
- reports
- self-annotated master game commentary

### 3.12 Hybrid AI architecture

This is one of the most important recent areas.

Main concept:

- not a single analysis source
- use persistent memory first when possible
- then opening explorer
- then tablebase
- then cloud eval
- then local-engine fallback

Main files touched:

- `lib/domain/services/hybrid_ai_analysis_service.dart`
- `lib/domain/services/learning_memory_service.dart`
- `lib/application/state/analysis_state.dart`
- `lib/application/controllers/analysis_controller.dart`
- `lib/application/providers.dart`
- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`
- `lib/domain/models/analysis_models.dart`
- `lib/ui/pages/mobile_analysis_page.dart`

New concepts introduced:

- `livePositionAnalysis`
- `isLiveAnalyzing`
- `liveAnalysisSource`
- `learned_position_memory`

Goal:

- trigger live hybrid analysis after manual moves
- reuse previously learned positions
- persist opening / middlegame / endgame knowledge gradually

### 3.13 Native ChessBase import

ChessBase `.cbh` + `.cbg` databases and `.cbv` archives are now decoded in
pure Dart, without Python / `python-chess`.

Added:

- `.cbh` header, `.cbg` record framing, move tokens and variations
- file-major slot model and stable pawn identity
- `.cbp/.cbt/.cbe` name tables (Windows-1252)
- custom start FEN and the Chess960 start block
- `.cbv` extraction with path-traversal protection
- isolate-based import, chunked PGN writes and import statistics
- `storedGamesFromCbhGames`, which skips malformed games and logs them
  (HATA_RAPORU CODE-015)

Main files:

- `lib/data/chessbase/`
- `lib/domain/services/cbh_import_service.dart`
- `lib/domain/services/cbh_game_mapper.dart`
- `test/chessbase_format_test.dart`
- `tool/chessbase_verify.dart`
- `docs/CHESSBASE-NATIVE-IMPORT.md`

Validation:

- `Database2022`: 1,010,341/1,010,341 games, 93,113,930 plies, 0 recovery,
  100% fully consumed.
- 205-game PGN sample: 205/205 exact matches.
- `flutter analyze` clean; 37 tests passing.
- Windows release rebuilt and runtime files synchronized.

## 4. Recent Commit Pattern

Recent work has focused on:

- hybrid AI architecture
- mobile puzzle improvements
- mobile games pagination, selection, and batch analysis
- mobile theme and card polish
- Lichess broadcast and online puzzle integration

Important note:

- several commits intentionally used the exact message `Hibrit yapay zeka mimarisi eklendi`
- this was a direct user request

## 5. Important User Preferences

These rules matter. A future AI should follow them.

### 5.1 Work style

- the user prefers fast iteration
- they do not want constant approval prompts
- they often want multiple steps completed in sequence
- they still expect clarity on important tradeoffs

### 5.2 Build / Git expectations

In many turns, the user wanted this flow:

- `flutter analyze`
- when needed, `flutter build windows --release`
- update runtime files
- commit
- `git push origin main`
- refresh emulator / app

This was not always completed in every turn, but it is the preferred workflow.

### 5.3 Terminology

- the user does not want visible `ply`
- visible UI should use `hamle` instead

### 5.4 Design direction

- mobile should feel closer to the desktop app
- oversized top navigation and clutter should be reduced
- broken or dark surfaces in the wrong theme should be cleaned up
- the design should remain professional, but can include controlled color accents

### 5.5 Local-only files

The user previously asked that these not be committed:

- `NEXT_SESSION_STATUS.md`
- `engine_path.txt`

## 6. Current Local State

At the time of writing, `git status --short` showed several untracked files and folders, including:

- `.gradle-signing/`
- `.gradle-temp/`
- `NEXT_SESSION_STATUS.md`
- `emulator_screen.png`
- `engine_path.txt`
- `gradle-home/`
- `training_data/index_manifest.json`
- various training-data PGN / TXT / PDF files
- `window_dump.xml`

Be careful deciding what should be committed.

Especially:

- `NEXT_SESSION_STATUS.md`
- `engine_path.txt`

should remain local unless the user explicitly changes that preference.

## 7. Key Files and Services

### 7.1 Data and database

- `lib/data/database/app_database.dart`
- `lib/data/repositories/analysis_repository.dart`

These contain:

- profile tables
- session state
- sync-endpoint data
- analysis bundles
- puzzle score
- learned-position memory

### 7.2 Analysis

- `lib/application/controllers/analysis_controller.dart`
- `lib/application/state/analysis_state.dart`
- `lib/domain/services/hybrid_ai_analysis_service.dart`
- `lib/domain/services/cloud_eval_service.dart`
- `lib/domain/services/tablebase_service.dart`
- `lib/domain/services/opening_explorer_service.dart`

### 7.3 Profile / coaching

- `lib/domain/services/opening_intelligence_service.dart`
- `lib/domain/services/profile_coach_service.dart`
- `lib/domain/services/progress_service.dart`
- `lib/domain/services/training_plan_service.dart`
- `lib/domain/services/weekly_report_service.dart`

### 7.4 Puzzle

- `lib/domain/services/lichess_puzzle_service.dart`
- `lib/domain/services/gm_puzzle_service.dart`
- `lib/domain/services/puzzle_focus_service.dart`
- `lib/domain/services/puzzle_session_service.dart`
- `lib/ui/pages/mobile_puzzle_page.dart`

### 7.5 Live broadcast / events

- `lib/domain/services/lichess_broadcast_service.dart`

### 7.6 Theme and UI

- `lib/theme.dart`
- `lib/ui/pages/my_home_page.dart`
- `lib/ui/pages/desktop_shell_page.dart`
- `lib/ui/pages/mobile_analysis_page.dart`

## 8. Active Problem Areas

These are the main areas a future session should inspect first.

### 8.1 Mobile analysis and manual-game flow

This area previously hit several assertion and layout problems:

- negative-width constraints
- `child._parent == this`
- dependents assertion
- duplicate move / DB constraint errors while saving manual games

Some of these were fixed, but this flow is regression-prone and should be re-tested after major edits.

### 8.2 Move notation formatting

The user wants notation closer to:

```text
1. d4 d5 2. c4 c6 3. cxd5 cxd5 4. Bf4 Nf6
```

Any places not using this style should be reviewed.

### 8.3 Light theme consistency

Light mode previously had dark remnants and contrast issues on some pages. All main screens should be reviewed again after visual changes.

### 8.4 Puzzle quality consistency

Puzzle works, but the experience across Online / GM / personal sections may still feel uneven.

### 8.5 Sync reliability

At one point the user reported that sync appeared successful but did not actually move data. Sync should be revalidated after major changes.

### 8.6 Training-data integration

The training-data library exists, but is not yet fully central to the product. Still-open areas:

- opening repertoire extraction
- middlegame plan memory
- endgame memory
- thematic tagging

## 9. Priority Backlog

This is a suggested next-work ordering.

### P0

- fully test manual game flow on mobile and desktop
- re-validate sync end to end
- remove all remaining visible `ply` in favor of `hamle`
- run light-theme surface audit

### P1

- make hybrid-analysis memory more visible in the UI
- build opening-repertoire extraction from analyzed user games
- connect training-data recommendations more tightly to current positions
- bring Online / GM / personal puzzle UX closer together

### P2

- separate opening / middlegame / endgame memory more cleanly at DB level
- add a tournament repertoire assistant
- expand report views
- optionally enrich local AI coding context with tools like contextplus

## 10. Done List

Quick-glance summary:

- mobile app redesigned
- Google sign-in added
- desktop + mobile sync infrastructure added
- Lichess and Chess.com imports added
- pagination, selection, and batch analysis improved
- manual game creation added
- puzzle score connected to profile
- Online / Lichess puzzle tab added
- live event cards and Lichess broadcast viewer added
- training-data structure expanded
- hybrid AI architecture added
- learned-position memory started persisting to the database

## 11. To-Do List

- make better use of the training-data library in contextual recommendations
- surface opening-repertoire recommendations directly in the app
- split hybrid AI memory more clearly into opening / middlegame / endgame
- make puzzle UX more polished and stable
- audit all themes and surfaces
- make sync easier to verify and test repeatedly

## 12. Test Checklist

Recommended checks after significant changes:

### Code quality

- `flutter analyze`

### Windows

- `flutter build windows --release`
- verify `chesscoach.exe` launches
- verify main workspace loads
- verify game open / analysis / sync flows

### Android / mobile

- app launches
- bottom navigation works
- Desk / Analysis / Coach / Games / Puzzle / Settings open
- light and dark themes are correct
- manual-game flow works
- board controls and safe-area layout are correct
- Online puzzle and live-broadcast sections open

### Sync

- desktop sync host starts
- mobile endpoint connection succeeds
- games actually appear on both sides

### Terminology

- no newly visible `ply`
- notation follows the intended chess format

## 13. Recommended Next Session Start

Suggested startup order:

1. Run `git status --short`.
2. Separate this documentation work from other local-only files.
3. Test manual game + analysis + save flow.
4. Test sync again.
5. Review light-theme surfaces.
6. Improve UI visibility for hybrid analysis memory.
7. Continue with training-data and repertoire intelligence as the next major package.

## 14. Final State Summary

ChessCoach is currently:

- desktop + mobile aware
- profile-based
- puzzle-enabled
- live-broadcast capable
- sync-enabled
- backed by a training-data library
- moving toward a persistent hybrid analysis system

Most important forward direction:

- make hybrid AI memory more persistent and more visible
- fully stabilize the mobile experience
- move training-data and repertoire intelligence into the center of the product

This file is meant to make project continuity easier for another AI or developer.
