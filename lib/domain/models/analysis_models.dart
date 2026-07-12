import 'dart:convert';

enum AnnotationSeverity { good, inaccuracy, mistake, blunder }

enum GamePhase { opening, middlegame, endgame }

class AppProfile {
  const AppProfile({
    required this.id,
    required this.username,
    required this.displayName,
    required this.authProvider,
    this.puzzleScore = 1200,
    this.googleEmail,
    this.email,
    this.hasPassword = false,
  });

  final int id;
  final String username;
  final String displayName;
  final String authProvider;
  final int puzzleScore;
  final String? googleEmail;
  final String? email;
  final bool hasPassword;

  bool get isGoogleProfile => authProvider == 'google';
}

class AnalysisRequest {
  const AnalysisRequest({required this.fen, this.depth = 18, this.multiPv = 3});

  final String fen;
  final int depth;
  final int multiPv;
}

class EngineScore {
  const EngineScore({this.centipawns, this.mate});

  final int? centipawns;
  final int? mate;

  String get label {
    if (mate != null) {
      return '#$mate';
    }
    final value = (centipawns ?? 0) / 100;
    return value >= 0
        ? '+${value.toStringAsFixed(2)}'
        : value.toStringAsFixed(2);
  }

  int toWhitePerspective(bool whiteToMove) {
    if (mate != null) {
      final sign = mate!.isNegative ? -1 : 1;
      return whiteToMove ? sign * 100000 : -sign * 100000;
    }
    return whiteToMove ? (centipawns ?? 0) : -(centipawns ?? 0);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'centipawns': centipawns,
        'mate': mate,
      };

  factory EngineScore.fromJson(Map<String, dynamic> json) => EngineScore(
        centipawns: json['centipawns'] as int?,
        mate: json['mate'] as int?,
      );
}

class EngineLine {
  const EngineLine({
    required this.multiPv,
    required this.depth,
    required this.score,
    required this.principalVariation,
  });

  final int multiPv;
  final int depth;
  final EngineScore score;
  final List<String> principalVariation;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'multiPv': multiPv,
        'depth': depth,
        'score': score.toJson(),
        'principalVariation': principalVariation,
      };

  factory EngineLine.fromJson(Map<String, dynamic> json) => EngineLine(
        multiPv: json['multiPv'] as int,
        depth: json['depth'] as int,
        score: EngineScore.fromJson(
          Map<String, dynamic>.from(json['score'] as Map),
        ),
        principalVariation: List<String>.from(
          json['principalVariation'] as List<dynamic>,
        ),
      );
}

class PositionAnalysis {
  const PositionAnalysis({
    required this.fen,
    required this.depth,
    required this.lines,
    this.bestMove,
    this.source,
  });

  final String fen;
  final int depth;
  final List<EngineLine> lines;
  final String? bestMove;

  /// Origin of this analysis: engine, cloud, tablebase, opening-explorer, memory, …
  final String? source;

  EngineLine? get primaryLine => lines.isEmpty ? null : lines.first;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fen': fen,
        'depth': depth,
        'bestMove': bestMove,
        'source': source,
        'lines': lines.map((item) => item.toJson()).toList(),
      };

  factory PositionAnalysis.fromJson(Map<String, dynamic> json) =>
      PositionAnalysis(
        fen: json['fen'] as String,
        depth: json['depth'] as int,
        bestMove: json['bestMove'] as String?,
        source: json['source'] as String?,
        lines: (json['lines'] as List<dynamic>)
            .map(
              (item) =>
                  EngineLine.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList(),
      );

  PositionAnalysis copyWith({
    String? fen,
    int? depth,
    List<EngineLine>? lines,
    String? bestMove,
    String? source,
  }) {
    return PositionAnalysis(
      fen: fen ?? this.fen,
      depth: depth ?? this.depth,
      lines: lines ?? this.lines,
      bestMove: bestMove ?? this.bestMove,
      source: source ?? this.source,
    );
  }
}

class VariationNode {
  final ParsedMove move;
  final List<VariationNode> variations;

  VariationNode({required this.move, this.variations = const []});

  VariationNode copyWith({
    ParsedMove? move,
    List<VariationNode>? variations,
  }) {
    return VariationNode(
      move: move ?? this.move,
      variations: variations ?? this.variations,
    );
  }
}

class ParsedMove {
  const ParsedMove({
    required this.ply,
    required this.san,
    required this.uci,
    required this.fenBefore,
    required this.fenAfter,
    required this.whiteMove,
  });

  final int ply;
  final String san;
  final String uci;
  final String fenBefore;
  final String fenAfter;
  final bool whiteMove;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ply': ply,
        'san': san,
        'uci': uci,
        'fenBefore': fenBefore,
        'fenAfter': fenAfter,
        'whiteMove': whiteMove,
      };

  factory ParsedMove.fromJson(Map<String, dynamic> json) => ParsedMove(
        ply: json['ply'] as int,
        san: json['san'] as String,
        uci: json['uci'] as String,
        fenBefore: json['fenBefore'] as String,
        fenAfter: json['fenAfter'] as String,
        whiteMove: json['whiteMove'] as bool,
      );
}

class LearnedPositionMemory {
  const LearnedPositionMemory({
    required this.fen,
    required this.phase,
    required this.bestMove,
    required this.scoreCp,
    required this.source,
    required this.hitCount,
    required this.lastSeenAt,
    this.note,
  });

  final String fen;
  final GamePhase phase;
  final String bestMove;
  final int scoreCp;
  final String source;
  final int hitCount;
  final DateTime lastSeenAt;
  final String? note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fen': fen,
        'phase': phase.name,
        'bestMove': bestMove,
        'scoreCp': scoreCp,
        'source': source,
        'hitCount': hitCount,
        'lastSeenAt': lastSeenAt.toIso8601String(),
        'note': note,
      };

  factory LearnedPositionMemory.fromJson(Map<String, dynamic> json) =>
      LearnedPositionMemory(
        fen: json['fen'] as String,
        phase: GamePhase.values.byName(json['phase'] as String),
        bestMove: json['bestMove'] as String,
        scoreCp: (json['scoreCp'] as num?)?.toInt() ?? 0,
        source: json['source'] as String? ?? 'memory',
        hitCount: (json['hitCount'] as num?)?.toInt() ?? 1,
        lastSeenAt: DateTime.tryParse(json['lastSeenAt'] as String? ?? '') ??
            DateTime.now().toUtc(),
        note: json['note'] as String?,
      );
}

class TrainingKnowledgeEntry {
  const TrainingKnowledgeEntry({
    required this.sourceId,
    required this.scope,
    required this.bucketKey,
    required this.bucketLabel,
    required this.title,
    required this.relativePath,
    required this.phase,
    required this.themes,
    required this.summary,
    required this.updatedAt,
  });

  final String sourceId;
  final String scope;
  final String bucketKey;
  final String bucketLabel;
  final String title;
  final String relativePath;
  final GamePhase phase;
  final List<String> themes;
  final String summary;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'sourceId': sourceId,
        'scope': scope,
        'bucketKey': bucketKey,
        'bucketLabel': bucketLabel,
        'title': title,
        'relativePath': relativePath,
        'phase': phase.name,
        'themes': themes,
        'summary': summary,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory TrainingKnowledgeEntry.fromJson(Map<String, dynamic> json) =>
      TrainingKnowledgeEntry(
        sourceId: json['sourceId'] as String,
        scope: json['scope'] as String? ?? 'shared',
        bucketKey: json['bucketKey'] as String? ?? '',
        bucketLabel: json['bucketLabel'] as String? ?? '',
        title: json['title'] as String? ?? 'Kaynak',
        relativePath: json['relativePath'] as String? ?? '',
        phase: GamePhase.values.byName(json['phase'] as String),
        themes: List<String>.from(json['themes'] as List<dynamic>? ?? const []),
        summary: json['summary'] as String? ?? '',
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now().toUtc(),
      );
}

class MoveAnnotation {
  const MoveAnnotation({
    required this.ply,
    required this.san,
    required this.uci,
    required this.phase,
    required this.severity,
    required this.evalBefore,
    required this.evalAfter,
    required this.centipawnLoss,
    required this.note,
  });

  final int ply;
  final String san;
  final String uci;
  final GamePhase phase;
  final AnnotationSeverity severity;
  final int evalBefore;
  final int evalAfter;
  final int centipawnLoss;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ply': ply,
        'san': san,
        'uci': uci,
        'phase': phase.name,
        'severity': severity.name,
        'evalBefore': evalBefore,
        'evalAfter': evalAfter,
        'centipawnLoss': centipawnLoss,
        'note': note,
      };

  factory MoveAnnotation.fromJson(Map<String, dynamic> json) => MoveAnnotation(
        ply: json['ply'] as int,
        san: json['san'] as String,
        uci: json['uci'] as String,
        phase: GamePhase.values.byName(json['phase'] as String),
        severity: AnnotationSeverity.values.byName(json['severity'] as String),
        evalBefore: json['evalBefore'] as int,
        evalAfter: json['evalAfter'] as int,
        centipawnLoss: json['centipawnLoss'] as int,
        note: json['note'] as String,
      );
}

class CoachingInsight {
  const CoachingInsight({
    required this.title,
    required this.body,
    required this.priority,
  });

  final String title;
  final String body;
  final int priority;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'body': body,
        'priority': priority,
      };

  factory CoachingInsight.fromJson(Map<String, dynamic> json) =>
      CoachingInsight(
        title: json['title'] as String,
        body: json['body'] as String,
        priority: json['priority'] as int,
      );
}

class GameAnalysisSummary {
  const GameAnalysisSummary({
    required this.summary,
    required this.insights,
    required this.nextGameRules,
    required this.trainingFocus,
    required this.confidenceNote,
  });

  final String summary;
  final List<CoachingInsight> insights;
  final List<String> nextGameRules;
  final List<String> trainingFocus;
  final String confidenceNote;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'summary': summary,
        'insights': insights.map((item) => item.toJson()).toList(),
        'nextGameRules': nextGameRules,
        'trainingFocus': trainingFocus,
        'confidenceNote': confidenceNote,
      };

  factory GameAnalysisSummary.fromJson(
    Map<String, dynamic> json,
  ) =>
      GameAnalysisSummary(
        summary: json['summary'] as String,
        insights: (json['insights'] as List<dynamic>)
            .map(
              (item) => CoachingInsight.fromJson(
                  Map<String, dynamic>.from(item as Map)),
            )
            .toList(),
        nextGameRules:
            List<String>.from(json['nextGameRules'] as List<dynamic>),
        trainingFocus:
            List<String>.from(json['trainingFocus'] as List<dynamic>),
        confidenceNote: json['confidenceNote'] as String,
      );
}

class OpeningMatch {
  const OpeningMatch({
    required this.name,
    required this.variation,
    required this.eco,
    required this.moveDepth,
  });

  final String name;
  final String variation;
  final String eco;
  final int moveDepth;

  String get displayName => variation.isEmpty ? name : '$name, $variation';
  String get localizedDisplayName => localizedVariation.isEmpty
      ? localizedName
      : '$localizedName, $localizedVariation';
  String get localizedName => _localizeOpeningLabel(name);
  String get localizedVariation => _localizeOpeningLabel(variation);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'variation': variation,
        'eco': eco,
        'moveDepth': moveDepth,
      };

  factory OpeningMatch.fromJson(Map<String, dynamic> json) => OpeningMatch(
        name: json['name'] as String,
        variation: json['variation'] as String? ?? '',
        eco: json['eco'] as String,
        moveDepth: json['moveDepth'] as int,
      );
}

class StoredGame {
  const StoredGame({
    required this.id,
    required this.title,
    required this.pgn,
    required this.moves,
    required this.headers,
    this.result,
    this.opening,
    this.summary,
    this.createdAt,
  });

  final int? id;
  final String title;
  final String pgn;
  final List<ParsedMove> moves;
  final Map<String, String> headers;
  final String? result;
  final OpeningMatch? opening;
  final GameAnalysisSummary? summary;
  final DateTime? createdAt;

  String get initialFen {
    if (moves.isNotEmpty) {
      return moves.first.fenBefore;
    }
    final headerFen = headers['FEN'];
    if (headerFen != null && headerFen.trim().isNotEmpty) {
      return headerFen.trim();
    }
    return kStartFen;
  }

  String get localizedTitle => _localizeGameTitle(title);
  String get whitePlayer => headers['White'] ?? 'Beyaz';
  String get blackPlayer => headers['Black'] ?? 'Siyah';
  bool get isLichessGame {
    final site = headers['Site'] ?? '';
    return site.contains('lichess.org/') || headers.containsKey('GameId');
  }

  bool get isChessComGame {
    final site = (headers['Site'] ?? '').toLowerCase();
    return site.contains('chess.com') || site.contains('chesscom');
  }

  StoredGame copyWith({
    int? id,
    String? title,
    String? pgn,
    List<ParsedMove>? moves,
    Map<String, String>? headers,
    String? result,
    OpeningMatch? opening,
    bool clearOpening = false,
    GameAnalysisSummary? summary,
    bool clearSummary = false,
    DateTime? createdAt,
  }) {
    return StoredGame(
      id: id ?? this.id,
      title: title ?? this.title,
      pgn: pgn ?? this.pgn,
      moves: moves ?? this.moves,
      headers: headers ?? this.headers,
      result: result ?? this.result,
      opening: clearOpening ? null : opening ?? this.opening,
      summary: clearSummary ? null : summary ?? this.summary,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'pgn': pgn,
        'moves': moves.map((item) => item.toJson()).toList(),
        'headers': headers,
        'result': result,
        'opening': opening?.toJson(),
        'summary': summary?.toJson(),
        'createdAt': createdAt?.toIso8601String(),
      };

  String encode() => jsonEncode(toJson());

  factory StoredGame.fromJson(Map<String, dynamic> json) => StoredGame(
        id: json['id'] as int?,
        title: json['title'] as String,
        pgn: json['pgn'] as String,
        moves: (json['moves'] as List<dynamic>)
            .map(
              (item) =>
                  ParsedMove.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList(),
        headers: Map<String, String>.from(json['headers'] as Map),
        result: json['result'] as String?,
        opening: json['opening'] == null
            ? null
            : OpeningMatch.fromJson(
                Map<String, dynamic>.from(json['opening'] as Map),
              ),
        summary: json['summary'] == null
            ? null
            : GameAnalysisSummary.fromJson(
                Map<String, dynamic>.from(json['summary'] as Map),
              ),
        createdAt: json['createdAt'] == null
            ? null
            : DateTime.tryParse(json['createdAt'] as String),
      );
}

String _localizeGameTitle(String value) {
  return value
      .replaceAll('Demo White', 'Ornek Beyaz')
      .replaceAll('Demo Black', 'Ornek Siyah')
      .replaceAll('White', 'Beyaz')
      .replaceAll('Black', 'Siyah')
      .replaceAll(' vs ', ' - ');
}

String _localizeOpeningLabel(String value) {
  return value
      .replaceAll('Italian Game', 'Italyan Oyunu')
      .replaceAll('Giuoco Piano', 'Sakin varyant')
      .replaceAll('Caro-Kann Defense', 'Caro-Kann Savunmasi')
      .replaceAll('Sicilian Defense', 'Sicilya Savunmasi')
      .replaceAll('Queen\'s Pawn Game', 'Vezir piyonu oyunu')
      .replaceAll('Queen\'s Gambit', 'Vezir Gambiti')
      .replaceAll('London System', 'Londra Sistemi')
      .replaceAll('Main Line', 'Ana varyant')
      .replaceAll('Open', 'Acik varyant');
}

class StoredAnalysisBundle {
  const StoredAnalysisBundle({
    required this.game,
    required this.analyses,
    required this.annotations,
    this.summary,
  });

  final StoredGame game;
  final List<PositionAnalysis> analyses;
  final List<MoveAnnotation> annotations;
  final GameAnalysisSummary? summary;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'game': game.toJson(),
        'analyses': analyses.map((item) => item.toJson()).toList(),
        'annotations': annotations.map((item) => item.toJson()).toList(),
        'summary': summary?.toJson(),
      };

  factory StoredAnalysisBundle.fromJson(Map<String, dynamic> json) =>
      StoredAnalysisBundle(
        game: StoredGame.fromJson(
          Map<String, dynamic>.from(json['game'] as Map),
        ),
        analyses: (json['analyses'] as List<dynamic>)
            .map(
              (item) => PositionAnalysis.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
        annotations: (json['annotations'] as List<dynamic>)
            .map(
              (item) => MoveAnnotation.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
        summary: json['summary'] == null
            ? null
            : GameAnalysisSummary.fromJson(
                Map<String, dynamic>.from(json['summary'] as Map),
              ),
      );
}

class DeviceSyncBundle {
  const DeviceSyncBundle({
    required this.exportedAt,
    required this.profile,
    required this.games,
    this.memories = const <LearnedPositionMemory>[],
  });

  final DateTime exportedAt;
  final AppProfile profile;
  final List<StoredAnalysisBundle> games;
  final List<LearnedPositionMemory> memories;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'exportedAt': exportedAt.toIso8601String(),
        'profile': <String, dynamic>{
          'id': profile.id,
          'username': profile.username,
          'displayName': profile.displayName,
          'authProvider': profile.authProvider,
          'puzzleScore': profile.puzzleScore,
          'googleEmail': profile.googleEmail,
          'email': profile.email,
        },
        'games': games.map((item) => item.toJson()).toList(),
        'memories': memories.map((item) => item.toJson()).toList(),
      };

  factory DeviceSyncBundle.fromJson(Map<String, dynamic> json) {
    final profileJson = Map<String, dynamic>.from(json['profile'] as Map);
    return DeviceSyncBundle(
      exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      profile: AppProfile(
        id: (profileJson['id'] as int?) ?? 0,
        username: profileJson['username'] as String? ?? 'unknown',
        displayName: profileJson['displayName'] as String? ?? 'Unknown',
        authProvider: profileJson['authProvider'] as String? ?? 'local',
        puzzleScore: (profileJson['puzzleScore'] as int?) ?? 1200,
        googleEmail: profileJson['googleEmail'] as String?,
        email: profileJson['email'] as String?,
      ),
      games: (json['games'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (item) => StoredAnalysisBundle.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      memories: (json['memories'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (item) => LearnedPositionMemory.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}

class DeviceSyncResult {
  const DeviceSyncResult({
    required this.endpoint,
    required this.importedGames,
    required this.updatedGames,
    required this.importedMemories,
    required this.updatedMemories,
    required this.profileName,
    required this.completedAt,
  });

  final String endpoint;
  final int importedGames;
  final int updatedGames;
  final int importedMemories;
  final int updatedMemories;
  final String profileName;
  final DateTime completedAt;
}

enum ProgressPeriod { sevenDays, thirtyDays, allTime }

extension ProgressPeriodX on ProgressPeriod {
  String get label => switch (this) {
        ProgressPeriod.sevenDays => 'Son 7 gun',
        ProgressPeriod.thirtyDays => 'Son 30 gun',
        ProgressPeriod.allTime => 'Tum zamanlar',
      };

  Duration? get lookback => switch (this) {
        ProgressPeriod.sevenDays => const Duration(days: 7),
        ProgressPeriod.thirtyDays => const Duration(days: 30),
        ProgressPeriod.allTime => null,
      };
}

class ProgressTrendPoint {
  const ProgressTrendPoint({
    required this.label,
    required this.timestamp,
    required this.gamesCount,
    required this.averageCentipawnLoss,
    required this.blunderRate,
  });

  final String label;
  final DateTime timestamp;
  final int gamesCount;
  final double averageCentipawnLoss;
  final double blunderRate;
}

class LichessRatingPoint {
  const LichessRatingPoint({
    required this.timestamp,
    required this.rating,
  });

  final DateTime timestamp;
  final int rating;
}

class LichessRatingSeries {
  const LichessRatingSeries({
    required this.perfKey,
    required this.label,
    required this.latestRating,
    required this.delta30d,
    required this.games,
    required this.points,
  });

  final String perfKey;
  final String label;
  final int latestRating;
  final int delta30d;
  final int games;
  final List<LichessRatingPoint> points;
}

class LichessProgressSnapshot {
  const LichessProgressSnapshot({
    required this.username,
    required this.totalGames,
    required this.series,
    required this.headline,
  });

  final String username;
  final int totalGames;
  final List<LichessRatingSeries> series;
  final String headline;
}

class ProgressSnapshot {
  const ProgressSnapshot({
    required this.period,
    required this.analyzedGames,
    required this.totalAnnotatedMoves,
    required this.averageCentipawnLoss,
    required this.blunderRate,
    required this.mistakeRate,
    required this.distinctOpenings,
    required this.weakestPhase,
    required this.strongestPhase,
    required this.trendDelta,
    required this.blunderTrendDelta,
    required this.windowStart,
    required this.windowEnd,
    required this.headline,
    required this.recommendations,
    required this.trendPoints,
  });

  final ProgressPeriod period;
  final int analyzedGames;
  final int totalAnnotatedMoves;
  final double averageCentipawnLoss;
  final double blunderRate;
  final double mistakeRate;
  final int distinctOpenings;
  final GamePhase weakestPhase;
  final GamePhase strongestPhase;
  final double trendDelta;
  final double blunderTrendDelta;
  final DateTime windowStart;
  final DateTime windowEnd;
  final String headline;
  final List<String> recommendations;
  final List<ProgressTrendPoint> trendPoints;

  bool get hasTrend => trendPoints.length >= 2;

  bool get isImproving => trendDelta > 0;

  String get periodLabel => period.label;

  String get dateRangeLabel {
    final startDay = windowStart.day.toString().padLeft(2, '0');
    final startMonth = windowStart.month.toString().padLeft(2, '0');
    final endDay = windowEnd.day.toString().padLeft(2, '0');
    final endMonth = windowEnd.month.toString().padLeft(2, '0');
    if (windowStart.year == windowEnd.year) {
      return '$startDay.$startMonth - $endDay.$endMonth.${windowEnd.year}';
    }
    return '$startDay.$startMonth.${windowStart.year} - $endDay.$endMonth.${windowEnd.year}';
  }
}

class OpeningStanding {
  const OpeningStanding({
    required this.eco,
    required this.openingName,
    required this.gamesCount,
    required this.averageCentipawnLoss,
    required this.blunderRate,
  });

  final String eco;
  final String openingName;
  final int gamesCount;
  final double averageCentipawnLoss;
  final double blunderRate;
}

class OpeningTreeNode {
  const OpeningTreeNode({
    required this.move,
    required this.frequency,
    required this.children,
  });

  final String move;
  final int frequency;
  final List<OpeningTreeNode> children;
}

class OpeningProfileSnapshot {
  const OpeningProfileSnapshot({
    required this.period,
    required this.analyzedGames,
    required this.distinctOpenings,
    required this.topOpenings,
    required this.weakestOpening,
    required this.repertoireTree,
    required this.headline,
    required this.recommendations,
  });

  final ProgressPeriod period;
  final int analyzedGames;
  final int distinctOpenings;
  final List<OpeningStanding> topOpenings;
  final OpeningStanding? weakestOpening;
  final List<OpeningTreeNode> repertoireTree;
  final String headline;
  final List<String> recommendations;
}

class TrainingPlanSession {
  const TrainingPlanSession({
    required this.title,
    required this.focus,
    required this.durationMinutes,
    required this.drill,
  });

  final String title;
  final String focus;
  final int durationMinutes;
  final String drill;
}

class WeeklyTrainingPlan {
  const WeeklyTrainingPlan({
    required this.headline,
    required this.totalMinutes,
    required this.primaryFocus,
    required this.sessions,
  });

  final String headline;
  final int totalMinutes;
  final String primaryFocus;
  final List<TrainingPlanSession> sessions;
}

class PuzzleFocusItem {
  const PuzzleFocusItem({
    required this.title,
    required this.sampleMove,
    required this.phase,
    required this.drill,
  });

  final String title;
  final String sampleMove;
  final GamePhase phase;
  final String drill;
}

class PuzzleFocusSnapshot {
  const PuzzleFocusSnapshot({
    required this.headline,
    required this.items,
  });

  final String headline;
  final List<PuzzleFocusItem> items;
}

class WeeklyReportSnapshot {
  const WeeklyReportSnapshot({
    required this.title,
    required this.headline,
    required this.summaryPoints,
    required this.focusAreas,
    required this.nextStep,
  });

  final String title;
  final String headline;
  final List<String> summaryPoints;
  final List<String> focusAreas;
  final String nextStep;
}

class ProfileCoachSnapshot {
  const ProfileCoachSnapshot({
    required this.analyzedGames,
    required this.totalAnnotatedMoves,
    required this.headline,
    required this.playerProfile,
    required this.overallAssessment,
    required this.recurringMistakes,
    required this.strengths,
    required this.openingAdvice,
    required this.gameAdvice,
    required this.trainingBlueprint,
    required this.specialFocus,
    required this.confidenceNote,
  });

  final int analyzedGames;
  final int totalAnnotatedMoves;
  final String headline;
  final String playerProfile;
  final String overallAssessment;
  final List<String> recurringMistakes;
  final List<String> strengths;
  final List<String> openingAdvice;
  final List<String> gameAdvice;
  final List<String> trainingBlueprint;
  final List<String> specialFocus;
  final String confidenceNote;
}

class PuzzleExercise {
  const PuzzleExercise({
    required this.title,
    required this.prompt,
    required this.phase,
    required this.fen,
    required this.expectedMove,
    required this.principalVariation,
    required this.sourceMoveLabel,
    required this.sourceGame,
    required this.note,
  });

  final String title;
  final String prompt;
  final GamePhase phase;
  final String fen;
  final String expectedMove;
  final List<String> principalVariation;
  final String sourceMoveLabel;
  final StoredGame sourceGame;
  final String note;
}

class PuzzleWorkspaceSnapshot {
  const PuzzleWorkspaceSnapshot({
    required this.headline,
    required this.exercises,
  });

  final String headline;
  final List<PuzzleExercise> exercises;
}

class LichessPuzzleTheme {
  const LichessPuzzleTheme({
    required this.key,
    required this.label,
  });

  final String key;
  final String label;
}

class LichessPuzzleThemeGroup {
  const LichessPuzzleThemeGroup({
    required this.key,
    required this.label,
    required this.themes,
  });

  final String key;
  final String label;
  final List<LichessPuzzleTheme> themes;
}

class LichessPuzzleItem {
  const LichessPuzzleItem({
    required this.id,
    required this.fen,
    required this.initialPly,
    required this.rating,
    required this.plays,
    required this.solution,
    required this.themes,
    required this.perf,
    required this.playersLabel,
    required this.pgn,
  });

  final String id;
  final String fen;
  final int initialPly;
  final int rating;
  final int plays;
  final List<String> solution;
  final List<String> themes;
  final String perf;
  final String playersLabel;
  final String pgn;
}

class TrainingDataBucketSummary {
  const TrainingDataBucketSummary({
    required this.key,
    required this.label,
    required this.fileCount,
    required this.formats,
  });

  final String key;
  final String label;
  final int fileCount;
  final List<String> formats;
}

class TrainingDataDocumentSummary {
  const TrainingDataDocumentSummary({
    required this.id,
    required this.scope,
    required this.bucketKey,
    required this.bucketLabel,
    required this.title,
    required this.fileName,
    required this.relativePath,
    required this.extension,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.tags,
    required this.preview,
  });

  final String id;
  final String scope;
  final String bucketKey;
  final String bucketLabel;
  final String title;
  final String fileName;
  final String relativePath;
  final String extension;
  final int sizeBytes;
  final DateTime modifiedAt;
  final List<String> tags;
  final String preview;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'scope': scope,
        'bucketKey': bucketKey,
        'bucketLabel': bucketLabel,
        'title': title,
        'fileName': fileName,
        'relativePath': relativePath,
        'extension': extension,
        'sizeBytes': sizeBytes,
        'modifiedAt': modifiedAt.toIso8601String(),
        'tags': tags,
        'preview': preview,
      };
}

class TrainingDataTagSummary {
  const TrainingDataTagSummary({
    required this.tag,
    required this.hits,
  });

  final String tag;
  final int hits;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tag': tag,
        'hits': hits,
      };
}

class TrainingDataIndexSnapshot {
  const TrainingDataIndexSnapshot({
    required this.rootPath,
    required this.manifestPath,
    required this.generatedAt,
    required this.sharedRootPath,
    required this.profileRootPath,
    required this.totalFiles,
    required this.sharedFiles,
    required this.profileFiles,
    required this.sharedBuckets,
    required this.profileBuckets,
    required this.documents,
    required this.topTags,
  });

  final String rootPath;
  final String manifestPath;
  final DateTime generatedAt;
  final String sharedRootPath;
  final String profileRootPath;
  final int totalFiles;
  final int sharedFiles;
  final int profileFiles;
  final List<TrainingDataBucketSummary> sharedBuckets;
  final List<TrainingDataBucketSummary> profileBuckets;
  final List<TrainingDataDocumentSummary> documents;
  final List<TrainingDataTagSummary> topTags;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rootPath': rootPath,
        'manifestPath': manifestPath,
        'generatedAt': generatedAt.toIso8601String(),
        'sharedRootPath': sharedRootPath,
        'profileRootPath': profileRootPath,
        'totalFiles': totalFiles,
        'sharedFiles': sharedFiles,
        'profileFiles': profileFiles,
        'sharedBuckets': sharedBuckets
            .map(
              (bucket) => <String, dynamic>{
                'key': bucket.key,
                'label': bucket.label,
                'fileCount': bucket.fileCount,
                'formats': bucket.formats,
              },
            )
            .toList(),
        'profileBuckets': profileBuckets
            .map(
              (bucket) => <String, dynamic>{
                'key': bucket.key,
                'label': bucket.label,
                'fileCount': bucket.fileCount,
                'formats': bucket.formats,
              },
            )
            .toList(),
        'documents': documents.map((document) => document.toJson()).toList(),
        'topTags': topTags.map((tag) => tag.toJson()).toList(),
      };
}

class CoachChatReply {
  const CoachChatReply({
    required this.answer,
    required this.supportingPoints,
    required this.followUpPrompts,
  });

  final String answer;
  final List<String> supportingPoints;
  final List<String> followUpPrompts;
}

const String kStartFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
