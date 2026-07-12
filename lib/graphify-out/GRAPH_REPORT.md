# Graph Report - D:\bot\chessanti\lib  (2026-07-05)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 2214 nodes · 2900 edges · 65 communities (62 shown, 3 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `77207574`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- [[_COMMUNITY_Analysis Page UI|Analysis Page UI]]
- [[_COMMUNITY_Analysis Data Models|Analysis Data Models]]
- [[_COMMUNITY_Analysis Archive View|Analysis Archive View]]
- [[_COMMUNITY_Mobile Page Components|Mobile Page Components]]
- [[_COMMUNITY_Chess Board Assets|Chess Board Assets]]
- [[_COMMUNITY_Analysis Logic Controller|Analysis Logic Controller]]
- [[_COMMUNITY_Dependency Injection Providers|Dependency Injection Providers]]
- [[_COMMUNITY_Analysis UI Widgets|Analysis UI Widgets]]
- [[_COMMUNITY_App State Providers|App State Providers]]
- [[_COMMUNITY_Database Profile Management|Database Profile Management]]
- [[_COMMUNITY_Lichess Puzzle Logic|Lichess Puzzle Logic]]
- [[_COMMUNITY_App Theme Configuration|App Theme Configuration]]
- [[_COMMUNITY_ChessBase File Import|ChessBase File Import]]
- [[_COMMUNITY_Training Data Indexing|Training Data Indexing]]
- [[_COMMUNITY_Analysis Progress State|Analysis Progress State]]
- [[_COMMUNITY_Google OAuth Service|Google OAuth Service]]
- [[_COMMUNITY_Text Encoding Utilities|Text Encoding Utilities]]
- [[_COMMUNITY_Lichess Broadcast Service|Lichess Broadcast Service]]
- [[_COMMUNITY_Analysis Repository|Analysis Repository]]
- [[_COMMUNITY_Desktop Stockfish Integration|Desktop Stockfish Integration]]
- [[_COMMUNITY_Mobile Stockfish Integration|Mobile Stockfish Integration]]
- [[_COMMUNITY_Lichess API Service|Lichess API Service]]
- [[_COMMUNITY_Opening Explorer Service|Opening Explorer Service]]
- [[_COMMUNITY_Cloud Backup Controller|Cloud Backup Controller]]
- [[_COMMUNITY_User Progress Service|User Progress Service]]
- [[_COMMUNITY_Device Sync Controller|Device Sync Controller]]
- [[_COMMUNITY_Device Sync Service|Device Sync Service]]
- [[_COMMUNITY_Lichess Broadcast Management|Lichess Broadcast Management]]
- [[_COMMUNITY_Mobile Auth UI|Mobile Auth UI]]
- [[_COMMUNITY_Google Drive Sync|Google Drive Sync]]
- [[_COMMUNITY_Authentication Controller|Authentication Controller]]
- [[_COMMUNITY_Hybrid AI Analysis|Hybrid AI Analysis]]
- [[_COMMUNITY_Chess.com API Service|Chess.com API Service]]
- [[_COMMUNITY_Lichess Puzzle Service|Lichess Puzzle Service]]
- [[_COMMUNITY_Coach Profile Service|Coach Profile Service]]
- [[_COMMUNITY_Tablebase Lookup Service|Tablebase Lookup Service]]
- [[_COMMUNITY_Desktop Auth UI|Desktop Auth UI]]
- [[_COMMUNITY_App Color Schemes|App Color Schemes]]
- [[_COMMUNITY_Opening Book Data|Opening Book Data]]
- [[_COMMUNITY_Coach Chat Service|Coach Chat Service]]
- [[_COMMUNITY_GM Puzzle Service|GM Puzzle Service]]
- [[_COMMUNITY_Engine Factory|Engine Factory]]
- [[_COMMUNITY_Chess Engine Interface|Chess Engine Interface]]
- [[_COMMUNITY_Cloud Evaluation Service|Cloud Evaluation Service]]
- [[_COMMUNITY_Opening Intelligence Service|Opening Intelligence Service]]
- [[_COMMUNITY_PGN Import Service|PGN Import Service]]
- [[_COMMUNITY_Stockfish Binary Locator|Stockfish Binary Locator]]
- [[_COMMUNITY_UCI Protocol Parser|UCI Protocol Parser]]
- [[_COMMUNITY_Training Plan Service|Training Plan Service]]
- [[_COMMUNITY_Chess Notation Utilities|Chess Notation Utilities]]
- [[_COMMUNITY_Puzzle Session Service|Puzzle Session Service]]
- [[_COMMUNITY_Workspace UI States|Workspace UI States]]
- [[_COMMUNITY_Custom Exception Classes|Custom Exception Classes]]
- [[_COMMUNITY_Training Knowledge Service|Training Knowledge Service]]
- [[_COMMUNITY_Board Rendering Assets|Board Rendering Assets]]
- [[_COMMUNITY_Opening Detection Service|Opening Detection Service]]
- [[_COMMUNITY_Rule-Based Coach Service|Rule-Based Coach Service]]
- [[_COMMUNITY_Learning Memory Service|Learning Memory Service]]
- [[_COMMUNITY_Puzzle Focus Service|Puzzle Focus Service]]
- [[_COMMUNITY_Weekly Report Service|Weekly Report Service]]
- [[_COMMUNITY_App Entry Point|App Entry Point]]
- [[_COMMUNITY_Navigation Handlers|Navigation Handlers]]
- [[_COMMUNITY_Analysis State Management|Analysis State Management]]
- [[_COMMUNITY_Database User Models|Database User Models]]
- [[_COMMUNITY_Progress Period Enums|Progress Period Enums]]

## God Nodes (most connected - your core abstractions)
1. `analysisProvider` - 19 edges
2. `build` - 19 edges
3. `_MyHomePageState` - 13 edges
4. `appDatabaseProvider` - 11 edges
5. `deviceSyncControllerProvider` - 10 edges
6. `_DesktopShellPageState` - 10 edges
7. `profileCoachSnapshotProvider` - 9 edges
8. `trainingDataIndexSnapshotProvider` - 9 edges
9. `_CoachWorkspaceState` - 9 edges
10. `_MobileAnalysisPageState` - 9 edges

## Surprising Connections (you probably didn't know these)
- `_syncNowAndFocusLocalGames` --references--> `deviceSyncControllerProvider`  [EXTRACTED]
  ui/pages/my_home_page.dart → application/providers.dart
- `_handleLichessMove` --references--> `analysisProvider`  [EXTRACTED]
  ui/pages/mobile_puzzle_page.dart → application/providers.dart
- `_refreshTrainingDataIndex` --references--> `trainingDataIndexSnapshotProvider`  [EXTRACTED]
  ui/pages/my_home_page.dart → application/providers.dart
- `_showCloudEvalTokenDialog` --references--> `appDatabaseProvider`  [EXTRACTED]
  ui/pages/my_home_page.dart → application/providers.dart
- `_showEngineSelectionDialog` --references--> `appDatabaseProvider`  [EXTRACTED]
  ui/pages/my_home_page.dart → application/providers.dart

## Import Cycles
- None detected.

## Communities (65 total, 3 thin omitted)

### Community 0 - "Analysis Page UI"
Cohesion: 0.01
Nodes (244): Alignment, AnalysisController get, double?, FocusNode, package:chesscoach/ui/pages/analysis_page.dart, static int, TextStyle?, actionLabel (+236 more)

### Community 1 - "Analysis Data Models"
Cohesion: 0.01
Nodes (214): analyses, AnalysisRequest, analyzedGames, annotations, AnnotationSeverity, answer, AppProfile, authProvider (+206 more)

### Community 2 - "Analysis Archive View"
Cohesion: 0.01
Nodes (144): BoxConstraints, Duration, MouseCursor, Offset, _AnalysisArchiveFilter, analyzedGames, annotation, annotationByPly (+136 more)

### Community 3 - "Mobile Page Components"
Cohesion: 0.02
Nodes (127): ColorScheme get, ProgressSnapshot, _ManualGameStartRequest, package:chesscoach/ui/pages/mobile_broadcast_page.dart, package:chesscoach/ui/pages/mobile_puzzle_page.dart, package:fl_chart/fl_chart.dart, Set, T (+119 more)

### Community 4 - "Chess Board Assets"
Cohesion: 0.02
Nodes (123): AssetImage, _BoardPiece, MoveAnnotation, ParsedMove, ProfileCoachSnapshot, TrainingKnowledgeEntry, IconData, _ManualGameMetadata (+115 more)

### Community 5 - "Analysis Logic Controller"
Cohesion: 0.02
Nodes (101): _analysisLabel, _analysisSequence, analyzeCurrentGame, analyzeFenLocally, _analyzeGame, analyzeGames, analyzeStartPosition, _appendFailedBatchGameKey (+93 more)

### Community 6 - "Dependency Injection Providers"
Cohesion: 0.02
Nodes (88): analysisRepositoryProvider, authProvider, buildPlan, buildSnapshot, buildSnapshots, bundles, cbhImportProvider, chessComServiceProvider (+80 more)

### Community 7 - "Analysis UI Widgets"
Cohesion: 0.03
Nodes (80): StatelessWidget, _AnalysisArchiveFilterChip, _AnalysisArchiveHeader, _AnalysisArchivePanel, _AnalysisArchiveRow, _AnalysisBoard, _AnalysisDesktopLayout, _AnimatedReveal (+72 more)

### Community 8 - "App State Providers"
Cohesion: 0.06
Nodes (79): build, ChessCoachApp, analysisProvider, appDatabaseProvider, cloudBackupControllerProvider, coachChatServiceProvider, deviceSyncControllerProvider, gmPuzzleWorkspaceSnapshotProvider (+71 more)

### Community 9 - "Database Profile Management"
Cohesion: 0.03
Nodes (71): _activateGoogleLinkedProfile, applyPuzzleScoreResult, beforeOpen, _bootstrapProfiles, cloudEvalToken, createLocalProfile, currentProfile, _currentProfileId (+63 more)

### Community 10 - "Lichess Puzzle Logic"
Cohesion: 0.04
Nodes (44): lichessPuzzleServiceProvider, bool?, package:chesscoach/domain/services/lichess_puzzle_service.dart, _applyMoveToFen, _attemptCorrect, _attemptFen, _boardFlipped, body (+36 more)

### Community 11 - "App Theme Configuration"
Cohesion: 0.04
Nodes (44): BorderSide, Color, EdgeInsetsGeometry, OutlinedBorder, package:flex_color_scheme/flex_color_scheme.dart, package:google_fonts/google_fonts.dart, static const Color, static const double (+36 more)

### Community 12 - "ChessBase File Import"
Cohesion: 0.05
Nodes (42): basename, CbhDatabaseFamily, CbhImportResult, CbhImportService, CbhStructuredGame, CbvArchiveInspection, convertCbvToPgn, convertToPgn (+34 more)

### Community 13 - "Training Data Indexing"
Cohesion: 0.05
Nodes (41): _analysisCharLimit, analysisText, _BucketGroupSnapshot, buckets, _buildBucketGroup, _buildDocumentSummary, _buildPgnAnalysisText, _buildPgnPreview (+33 more)

### Community 14 - "Analysis Progress State"
Cohesion: 0.05
Nodes (40): analyses, analysisCurrentStep, analysisRunId, analysisStepLabel, analysisTotalSteps, annotations, batchAnalysisCurrentGame, batchAnalysisTotalGames (+32 more)

### Community 15 - "Google OAuth Service"
Cohesion: 0.05
Nodes (37): authenticate, _authenticateBrowser, _authenticateNative, authorizationHeadersForScopes, authUri, _browserAccessToken, charset, clientId (+29 more)

### Community 16 - "Text Encoding Utilities"
Cohesion: 0.05
Nodes (36): return, asciiLower, best, _bestAsciiReplacement, bestScore, buffer, candidate, candidates (+28 more)

### Community 17 - "Lichess Broadcast Service"
Cohesion: 0.08
Nodes (27): lichessBroadcastServiceProvider, Future, package:chesscoach/domain/services/lichess_broadcast_service.dart, package:chesscoach/ui/pages/mobile_analysis_page.dart, Timer?, _autoRefresh, build, createState (+19 more)

### Community 18 - "Analysis Repository"
Cohesion: 0.08
Nodes (26): AnalysisRepository, chessComMaxGames, chessComUsername, CloudImportPreferences, _database, DriftAnalysisRepository, init, lichessMaxGames (+18 more)

### Community 19 - "Desktop Stockfish Integration"
Cohesion: 0.08
Nodes (23): Completer, _analysisCompleter, _analysisController, analysisStream, analyze, cancelAnalysis, _completeAnalysisWithCancellation, _currentFen (+15 more)

### Community 20 - "Mobile Stockfish Integration"
Cohesion: 0.09
Nodes (22): _analysisCompleter, _analysisController, analysisStream, analyze, cancelAnalysis, _completeAnalysisWithCancellation, _currentFen, _engine (+14 more)

### Community 21 - "Lichess API Service"
Cohesion: 0.10
Nodes (20): _deltaLast30Days, fetchProgressSnapshot, fetchTopPlayers, fetchUserGames, fetchUserPgns, _getJson, LichessService, LichessTopPlayer (+12 more)

### Community 22 - "Opening Explorer Service"
Cohesion: 0.10
Nodes (20): black, _candidateEndpoints, draws, _ExplorerMove, ExplorerSource, fetchBookAnalysis, _fetchSequential, _fetchSourceMoves (+12 more)

### Community 23 - "Cloud Backup Controller"
Cohesion: 0.11
Nodes (19): backupFound, backupNow, backupNowSilently, CloudBackupController, CloudBackupState, CloudRestoreOutcome, cloudSyncService, copyWith (+11 more)

### Community 24 - "User Progress Service"
Cohesion: 0.10
Nodes (19): _averageBlunderRate, _averageBundleCpl, _averageCplForPhase, blunderDelta, _blunderRateForBundle, _buildBucketLabel, _buildHeadline, _buildRecommendations (+11 more)

### Community 25 - "Device Sync Controller"
Cohesion: 0.11
Nodes (18): copyWith, database, DeviceSyncController, DeviceSyncState, ensureDesktopHost, hostStatus, isSyncing, lastResult (+10 more)

### Community 26 - "Device Sync Service"
Cohesion: 0.11
Nodes (18): DesktopSyncHostStatus get, defaultMobileEndpoint, DesktopSyncHostStatus, DeviceSyncService, emulatorUrl, ensureDesktopHost, error, _handleRequest (+10 more)

### Community 27 - "Lichess Broadcast Management"
Cohesion: 0.11
Nodes (18): defaultRoundId, fetchBroadcasts, _fetchRoundPgn, fetchRoundSnapshot, games, id, LichessBroadcastRound, LichessBroadcastRoundSnapshot (+10 more)

### Community 28 - "Mobile Auth UI"
Cohesion: 0.12
Nodes (17): package:chesscoach/ui/pages/my_home_page.dart, _AuthBrand, build, _buildLoginView, controller, createState, _displayNameController, dispose (+9 more)

### Community 29 - "Google Drive Sync"
Cohesion: 0.12
Nodes (16): dart:math, DateTime?, _backupFileName, CloudBackupUploadResult, completedAt, _createBackup, created, downloadBundle (+8 more)

### Community 30 - "Authentication Controller"
Cohesion: 0.12
Nodes (15): AuthController, database, googleOAuthService, _load, loginLocal, loginWithGoogle, logout, refreshCurrentProfile (+7 more)

### Community 31 - "Hybrid AI Analysis"
Cohesion: 0.12
Nodes (15): PositionAnalysis, analysis, analyzePosition, cloudEvalService, HybridAiAnalysisService, HybridAnalysisResult, openingExplorerService, repository (+7 more)

### Community 32 - "Chess.com API Service"
Cohesion: 0.12
Nodes (15): ChessComService, ChessComUserGamesResponse, _extractGameTimeMs, fetchUserGames, fetchUserPgns, _getJson, _markRateLimited, message (+7 more)

### Community 33 - "Lichess Puzzle Service"
Cohesion: 0.12
Nodes (15): _fenFromGamePgn, fetchNext, _fetchRemote, LichessPuzzleService, _markRateLimited, _nextAllowedRequestAt, _pgnImportService, _serialQueue (+7 more)

### Community 34 - "Coach Profile Service"
Cohesion: 0.12
Nodes (15): _buildGameAdvice, _buildHeadline, _buildOpeningAdvice, _buildOverallAssessment, _buildPlayerProfile, _buildRecurringMistakes, buildSnapshot, _buildSpecialFocus (+7 more)

### Community 35 - "Tablebase Lookup Service"
Cohesion: 0.12
Nodes (15): _database, _enqueueSingleRequest, fetchExact, _fetchRemote, _isTablebaseEligible, _markRateLimited, _nextAllowedRequestAt, _parseAnalysis (+7 more)

### Community 36 - "Desktop Auth UI"
Cohesion: 0.13
Nodes (15): package:chesscoach/application/providers.dart, package:chesscoach/ui/pages/desktop_shell_page.dart, package:fluent_ui/fluent_ui.dart, TextEditingController, AuthGatePage, _AuthGatePageState, build, _buildLoginView (+7 more)

### Community 37 - "App Color Schemes"
Cohesion: 0.13
Nodes (14): _darkBg, _darkSurface, _darkTextPrimary, _darkTextSecondary, _lightBg, _lightSurface, _lightTextPrimary, _lightTextSecondary (+6 more)

### Community 38 - "Opening Book Data"
Cohesion: 0.13
Nodes (14): dart:convert, builtIn, eco, entries, fromJson, loadFromAssets, loadOrBuiltIn, match (+6 more)

### Community 39 - "Coach Chat Service"
Cohesion: 0.14
Nodes (13): buildWelcome, CoachChatService, _gameReply, _generalReply, _matches, _openingReply, _phaseLabel, _profileReply (+5 more)

### Community 40 - "GM Puzzle Service"
Cohesion: 0.14
Nodes (13): buildSnapshot, exercise, _extractCandidates, GmPuzzleService, _loadCandidatePlayers, _phaseForPly, _RankedPuzzleExercise, _safeTopPlayers (+5 more)

### Community 41 - "Engine Factory"
Cohesion: 0.14
Nodes (13): configureMobileEngine, create, EngineFactory, _mobileCustomEnginePath, _useEmbeddedMobileEngine, package:chesscoach/engine/chess_engine.dart, package:chesscoach/engine/desktop_stockfish.dart, package:chesscoach/engine/mobile_stockfish.dart (+5 more)

### Community 42 - "Chess Engine Interface"
Cohesion: 0.15
Nodes (12): dart:async, analysisStream, analyze, cancelAnalysis, ChessEngine, newGame, setPosition, start (+4 more)

### Community 43 - "Cloud Evaluation Service"
Cohesion: 0.15
Nodes (12): dart:io, CloudEvalService, _database, _enqueueSingleRequest, fetch, _fetchRemote, _markRateLimited, _nextAllowedRequestAt (+4 more)

### Community 44 - "Opening Intelligence Service"
Cohesion: 0.15
Nodes (12): _buildHeadline, _buildRecommendations, _buildRepertoireTree, buildSnapshot, children, _filterBundlesForPeriod, frequency, move (+4 more)

### Community 45 - "PGN Import Service"
Cohesion: 0.15
Nodes (12): detectedChunks, games, importGames, importGamesWithReport, importSingleGame, message, PgnImportBatchResult, PgnImportService (+4 more)

### Community 46 - "Stockfish Binary Locator"
Cohesion: 0.15
Nodes (12): _candidateRoots, candidates, exists, expectedRelativePath, _join, locate, _relativePathForPlatform, resolvedPath (+4 more)

### Community 47 - "UCI Protocol Parser"
Cohesion: 0.18
Nodes (10): EngineScore, depth, multiPv, parseBestMove, ParsedInfoLine, parseInfo, pv, score (+2 more)

### Community 48 - "Training Plan Service"
Cohesion: 0.18
Nodes (10): _buildHeadline, buildPlan, _buildPrimaryFocus, _mistakeDrill, _mistakeFocus, _openingDrill, _openingFocus, _phaseDrill (+2 more)

### Community 49 - "Chess Notation Utilities"
Cohesion: 0.18
Nodes (10): buffer, formatMoveNumberValue, formatMoveReference, formatNotationLine, formatNotationPair, join, moveNumberFromPly, normalizedBlack (+2 more)

### Community 50 - "Puzzle Session Service"
Cohesion: 0.20
Nodes (9): PuzzleExercise, buildSnapshot, exercise, _filterBundlesForPeriod, _promptFor, PuzzleSessionService, _RankedExercise, score (+1 more)

### Community 51 - "Workspace UI States"
Cohesion: 0.32
Nodes (8): State, StatefulWidget, _AnalysisRightWorkspace, _AnalysisRightWorkspaceState, _HoverSurface, _HoverSurfaceState, _SettingsWorkspace, _SettingsWorkspaceState

### Community 52 - "Custom Exception Classes"
Cohesion: 0.29
Nodes (7): CbhImportException, ChessComImportException, GoogleOAuthException, LichessImportException, PgnImportException, AnalysisCancelledException, Exception

### Community 53 - "Training Knowledge Service"
Cohesion: 0.29
Nodes (6): buildEntries, _phaseTags, _resolvePhase, _toEntry, TrainingKnowledgeService, static const Set

### Community 54 - "Board Rendering Assets"
Cohesion: 0.29
Nodes (6): package:chessground/chessground.dart, package:dartchess/dartchess.dart, package:fast_immutable_collections/fast_immutable_collections.dart, package:flutter/widgets.dart, PieceAssets, centeredCburnettPieceAssets

### Community 55 - "Opening Detection Service"
Cohesion: 0.33
Nodes (5): OpeningBook, _book, detect, OpeningService, package:chesscoach/data/opening/opening_book.dart

### Community 56 - "Rule-Based Coach Service"
Cohesion: 0.40
Nodes (5): buildSummary, CoachService, _moveStepFromPly, RuleBasedCoachService, package:collection/collection.dart

### Community 57 - "Learning Memory Service"
Cohesion: 0.33
Nodes (5): buildMemories, LearningMemoryService, _phaseForMove, _scoreCp, package:chesscoach/domain/models/analysis_models.dart

### Community 58 - "Puzzle Focus Service"
Cohesion: 0.33
Nodes (5): _buildDrill, buildSnapshot, _filterBundlesForPeriod, _inferTheme, PuzzleFocusService

### Community 59 - "Weekly Report Service"
Cohesion: 0.33
Nodes (5): _buildHeadline, _buildNextStep, buildSnapshot, _phaseLabel, WeeklyReportService

### Community 60 - "App Entry Point"
Cohesion: 0.40
Nodes (4): main, package:chesscoach/app.dart, package:flutter/material.dart, package:flutter_riverpod/flutter_riverpod.dart

### Community 61 - "Navigation Handlers"
Cohesion: 0.50
Nodes (4): FluentPageRoute, _openAnalysis, _openStoredGameInDetail, _startManualGame

## Knowledge Gaps
- **1723 isolated node(s):** `_darkBg`, `_darkSurface`, `_darkTextPrimary`, `_darkTextSecondary`, `_lightBg` (+1718 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **3 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `StoredGame` connect `Analysis Progress State` to `Analysis Page UI`, `Analysis Data Models`, `Analysis Archive View`, `Chess Board Assets`?**
  _High betweenness centrality (0.011) - this node is a cross-community bridge._
- **Why does `PositionAnalysis` connect `Hybrid AI Analysis` to `Analysis Data Models`, `Analysis Archive View`, `Chess Board Assets`, `Analysis Progress State`, `Desktop Stockfish Integration`, `Mobile Stockfish Integration`?**
  _High betweenness centrality (0.011) - this node is a cross-community bridge._
- **Why does `_DbUser` connect `Database User Models` to `Database Profile Management`?**
  _High betweenness centrality (0.010) - this node is a cross-community bridge._
- **What connects `_darkBg`, `_darkSurface`, `_darkTextPrimary` to the rest of the system?**
  _1723 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Analysis Page UI` be split into smaller, more focused modules?**
  _Cohesion score 0.00816326530612245 - nodes in this community are weakly interconnected._
- **Should `Analysis Data Models` be split into smaller, more focused modules?**
  _Cohesion score 0.009302325581395349 - nodes in this community are weakly interconnected._
- **Should `Analysis Archive View` be split into smaller, more focused modules?**
  _Cohesion score 0.013793103448275862 - nodes in this community are weakly interconnected._