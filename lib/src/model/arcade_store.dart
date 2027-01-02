import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';

@immutable
class RatingSnapshot {
  const RatingSnapshot({
    this.rating = kDefaultRating,
    this.rd = kDefaultRd,
    this.vol = kDefaultVolatility,
    this.games = 0,
    this.peakRating = kDefaultRating,
    this.lastDelta,
    this.updatedAt,
  });

  final double rating;
  final double rd;
  final double vol;
  final int games;
  final double peakRating;
  final int? lastDelta;
  final int? updatedAt;

  bool get isProvisional => rd > kProvisionalRd;

  String get formatted => Glicko2Helper.formatRating(rating, rd);

  factory RatingSnapshot.fromJson(
    Map<String, dynamic>? json, {
    double fallbackRating = kDefaultRating,
    double fallbackRd = kDefaultRd,
  }) {
    if (json == null) {
      return RatingSnapshot(
        rating: fallbackRating,
        rd: fallbackRd,
        peakRating: fallbackRating,
      );
    }
    final rating = (json['rating'] as num?)?.toDouble() ?? fallbackRating;
    final rd = (json['rd'] as num?)?.toDouble() ?? fallbackRd;
    return RatingSnapshot(
      rating: rating,
      rd: rd,
      vol: (json['vol'] as num?)?.toDouble() ?? kDefaultVolatility,
      games: (json['games'] as num?)?.toInt() ?? 0,
      peakRating: (json['peakRating'] as num?)?.toDouble() ?? rating,
      lastDelta: (json['lastDelta'] as num?)?.round(),
      updatedAt: (json['updatedAt'] as num?)?.toInt(),
    );
  }
}

@immutable
class RatingPoint {
  const RatingPoint({
    required this.ts,
    required this.rating,
    required this.rd,
    this.delta,
    this.diff,
    this.outcome,
  });

  final int ts;
  final double rating;
  final double rd;
  final int? delta;
  final String? diff;
  final String? outcome;

  factory RatingPoint.fromJson(Map<String, dynamic> json) {
    return RatingPoint(
      ts: (json['ts'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? kDefaultRating,
      rd: (json['rd'] as num?)?.toDouble() ?? kDefaultRd,
      delta: (json['delta'] as num?)?.round(),
      diff: json['diff']?.toString(),
      outcome: json['outcome']?.toString(),
    );
  }
}

@immutable
class GameStats {
  const GameStats({
    required this.gameId,
    this.gamesPlayed = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.resignations = 0,
    this.totalMoves = 0,
    this.totalDurationMs = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.lastPlayedAt,
    this.rating = const RatingSnapshot(),
    this.engineRatings = const {},
    this.ratingHistory = const [],
  });

  final String gameId;
  final int gamesPlayed;
  final int wins;
  final int losses;
  final int draws;
  final int resignations;
  final int totalMoves;
  final int totalDurationMs;
  final int currentStreak;
  final int bestStreak;
  final int? lastPlayedAt;
  final RatingSnapshot rating;
  final Map<String, RatingSnapshot> engineRatings;
  final List<RatingPoint> ratingHistory;

  int? get winRatePercent {
    final decisive = wins + losses;
    if (decisive == 0) return null;
    return ((wins / decisive) * 100).round();
  }

  factory GameStats.fromJson(String gameId, Map<String, dynamic>? json) {
    final engineMap = <String, RatingSnapshot>{};
    final rawEngines = json?['engineRatings'];
    for (final level in kDifficultyLevels) {
      final fallback = Glicko2Helper.initialEngineRating(gameId, level).toDouble();
      final raw = rawEngines is Map<String, dynamic>
          ? rawEngines[level] as Map<String, dynamic>?
          : null;
      engineMap[level] = RatingSnapshot.fromJson(
        raw,
        fallbackRating: fallback,
        fallbackRd: kDefaultEngineRd,
      );
    }

    final historyList = <RatingPoint>[];
    final rawHistory = json?['ratingHistory'];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map<String, dynamic>) {
          historyList.add(RatingPoint.fromJson(item));
        }
      }
    }

    return GameStats(
      gameId: gameId,
      gamesPlayed: (json?['gamesPlayed'] as num?)?.toInt() ?? 0,
      wins: (json?['wins'] as num?)?.toInt() ?? 0,
      losses: (json?['losses'] as num?)?.toInt() ?? 0,
      draws: (json?['draws'] as num?)?.toInt() ?? 0,
      resignations: (json?['resignations'] as num?)?.toInt() ?? 0,
      totalMoves: (json?['totalMoves'] as num?)?.toInt() ?? 0,
      totalDurationMs: (json?['totalDurationMs'] as num?)?.toInt() ?? 0,
      currentStreak: (json?['currentStreak'] as num?)?.toInt() ?? 0,
      bestStreak: (json?['bestStreak'] as num?)?.toInt() ?? 0,
      lastPlayedAt: (json?['lastPlayedAt'] as num?)?.toInt(),
      rating: RatingSnapshot.fromJson(
        json?['rating'] as Map<String, dynamic>?,
      ),
      engineRatings: engineMap,
      ratingHistory: historyList,
    );
  }
}

@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.gameId,
    required this.mode,
    required this.outcomeForUser,
    required this.resultLabel,
    required this.moveCount,
    required this.endedAt,
    required this.durationMs,
    this.variant,
    this.difficulty,
    this.endReason,
    this.ratingDelta,
    this.moves = const [],
  });

  final String id;
  final String gameId;
  final String mode;
  final String outcomeForUser;
  final String resultLabel;
  final int moveCount;
  final int endedAt;
  final int durationMs;
  final String? variant;
  final String? difficulty;
  final String? endReason;
  final int? ratingDelta;
  final List<String> moves;

  factory HistoryEntry.fromJson(String gameId, Map<String, dynamic> json) {
    final rawRatingChange = json['ratingChange'];
    int? delta;
    if (rawRatingChange is Map<String, dynamic>) {
      delta = (rawRatingChange['playerDelta'] as num?)?.round();
    }
    final rawMoves = json['moves'];
    return HistoryEntry(
      id: json['id']?.toString() ?? '',
      gameId: gameId,
      mode: json['mode']?.toString() ?? 'ai',
      outcomeForUser: json['outcomeForUser']?.toString() ?? 'draw',
      resultLabel: json['resultLabel']?.toString() ?? 'Game finished',
      moveCount: (json['moveCount'] as num?)?.toInt() ?? 0,
      endedAt: (json['endedAt'] as num?)?.toInt() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      variant: json['variant']?.toString(),
      difficulty: json['difficulty']?.toString(),
      endReason: json['endReason']?.toString(),
      ratingDelta: delta,
      moves: rawMoves is List
          ? rawMoves.map((e) => e.toString()).toList(growable: false)
          : const [],
    );
  }
}

@immutable
class ActiveGameSummary {
  const ActiveGameSummary({
    required this.gameId,
    required this.mode,
    this.difficulty,
    this.variant,
    this.moveCount = 0,
    this.updatedAt,
  });

  final String gameId;
  final String mode;
  final String? difficulty;
  final String? variant;
  final int moveCount;
  final int? updatedAt;
}

@immutable
class AggregateStats {
  const AggregateStats({
    required this.gamesPlayed,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.totalMoves,
    required this.totalDurationMs,
    required this.activeGamesCount,
  });

  final int gamesPlayed;
  final int wins;
  final int losses;
  final int draws;
  final int totalMoves;
  final int totalDurationMs;
  final int activeGamesCount;

  int? get winRatePercent {
    final decisive = wins + losses;
    if (decisive == 0) return null;
    return ((wins / decisive) * 100).round();
  }
}

/// Immutable representation of `vaibhav_games_data_v1` shared seamlessly
/// between the native Flutter screens and the offline WebView game engines.
@immutable
class ArcadeStore {
  const ArcadeStore({
    required this.rawJson,
    required this.stats,
    required this.history,
    required this.activeGames,
    required this.preferences,
  });

  final String rawJson;
  final Map<String, GameStats> stats;
  final List<HistoryEntry> history;
  final Map<String, ActiveGameSummary> activeGames;
  final Map<String, Map<String, dynamic>> preferences;

  factory ArcadeStore.empty() => ArcadeStore.fromRawJson(null);

  factory ArcadeStore.fromRawJson(String? raw) {
    Map<String, dynamic> decoded = {};
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final parsed = jsonDecode(raw);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
        }
      } catch (_) {
        decoded = {};
      }
    }

    final rawStats = decoded['stats'] is Map<String, dynamic>
        ? decoded['stats'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final statsMap = <String, GameStats>{};
    for (final game in kAllGames) {
      final gameJson = rawStats[game.id] is Map<String, dynamic>
          ? rawStats[game.id] as Map<String, dynamic>
          : null;
      statsMap[game.id] = GameStats.fromJson(game.id, gameJson);
    }

    final rawHistory = decoded['history'] is Map<String, dynamic>
        ? decoded['history'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final allHistory = <HistoryEntry>[];
    for (final game in kAllGames) {
      final list = rawHistory[game.id];
      if (list is List) {
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            allHistory.add(HistoryEntry.fromJson(game.id, item));
          }
        }
      }
    }
    allHistory.sort((a, b) => b.endedAt.compareTo(a.endedAt));

    final rawActive = decoded['activeGames'] is Map<String, dynamic>
        ? decoded['activeGames'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final activeMap = <String, ActiveGameSummary>{};
    for (final game in kAllGames) {
      final act = rawActive[game.id];
      if (act is Map<String, dynamic> &&
          act['hasProgress'] == true &&
          act['isFinished'] != true) {
        final moves = act['moves'];
        activeMap[game.id] = ActiveGameSummary(
          gameId: game.id,
          mode: act['mode']?.toString() ?? 'ai',
          difficulty: act['difficulty']?.toString(),
          variant: act['variant']?.toString(),
          moveCount: moves is List
              ? moves.length
              : ((act['moveCount'] as num?)?.toInt() ?? 0),
          updatedAt: (act['updatedAt'] as num?)?.toInt(),
        );
      }
    }

    final rawPrefs = decoded['preferences'] is Map<String, dynamic>
        ? decoded['preferences'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final prefsMap = <String, Map<String, dynamic>>{};
    for (final game in kAllGames) {
      final p = rawPrefs[game.id];
      prefsMap[game.id] = p is Map<String, dynamic>
          ? Map<String, dynamic>.from(p)
          : <String, dynamic>{};
    }

    final normalizedRaw = raw != null && raw.trim().isNotEmpty ? raw : '';
    return ArcadeStore(
      rawJson: normalizedRaw,
      stats: statsMap,
      history: allHistory,
      activeGames: activeMap,
      preferences: prefsMap,
    );
  }

  GameStats statsFor(String gameId) =>
      stats[gameId] ?? GameStats.fromJson(gameId, null);

  AggregateStats get aggregate {
    var played = 0;
    var wins = 0;
    var losses = 0;
    var draws = 0;
    var moves = 0;
    var duration = 0;
    for (final gs in stats.values) {
      played += gs.gamesPlayed;
      wins += gs.wins;
      losses += gs.losses;
      draws += gs.draws;
      moves += gs.totalMoves;
      duration += gs.totalDurationMs;
    }
    return AggregateStats(
      gamesPlayed: played,
      wins: wins,
      losses: losses,
      draws: draws,
      totalMoves: moves,
      totalDurationMs: duration,
      activeGamesCount: activeGames.length,
    );
  }

  /// Applies quick-launch preference overrides into the serialized JSON so
  /// games without full URL query parsing (Othello, Connect 4, Shogi, Go, TTT)
  /// immediately pick up the user's chosen settings.
  String applyLaunchConfigJson(GameLaunchConfig config) {
    final map = _decodeMutableRoot();
    final prefs = (map['preferences'] is Map<String, dynamic>)
        ? Map<String, dynamic>.from(map['preferences'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final gamePrefs = (prefs[config.gameId] is Map<String, dynamic>)
        ? Map<String, dynamic>.from(prefs[config.gameId] as Map<String, dynamic>)
        : <String, dynamic>{};
    final meta = findGameMeta(config.gameId);

    if (config.mode != null) gamePrefs['mode'] = config.mode;
    if (config.difficulty != null) gamePrefs['difficulty'] = config.difficulty;
    if (config.timeControl != null && (meta?.hasClock ?? false)) {
      gamePrefs['timeControl'] = config.timeControl;
    }
    if (config.color != null && meta != null) {
      gamePrefs[meta.colorPrefKey] = config.color;
    }
    if (config.variant != null) gamePrefs['variant'] = config.variant;
    if (config.pieceSet != null) gamePrefs['pieceSet'] = config.pieceSet;

    prefs[config.gameId] = gamePrefs;
    map['preferences'] = prefs;

    // Starting a freshly configured match clears any stale resumable snapshot.
    if (config.hasPreferenceOverrides) {
      final active = (map['activeGames'] is Map<String, dynamic>)
          ? Map<String, dynamic>.from(
              map['activeGames'] as Map<String, dynamic>,
            )
          : <String, dynamic>{};
      active[config.gameId] = null;
      map['activeGames'] = active;
    }

    return jsonEncode(map);
  }

  /// Applies global sound preference across all 8 game preference entries.
  String applySoundEnabledJson(bool enabled) {
    final map = _decodeMutableRoot();
    final prefs = (map['preferences'] is Map<String, dynamic>)
        ? Map<String, dynamic>.from(map['preferences'] as Map<String, dynamic>)
        : <String, dynamic>{};
    for (final game in kAllGames) {
      final gp = prefs[game.id] is Map<String, dynamic>
          ? Map<String, dynamic>.from(prefs[game.id] as Map<String, dynamic>)
          : <String, dynamic>{};
      gp['soundEnabled'] = enabled;
      prefs[game.id] = gp;
    }
    map['preferences'] = prefs;
    final settings = map['settings'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['settings'] as Map<String, dynamic>)
        : <String, dynamic>{};
    settings['soundEnabled'] = enabled;
    map['settings'] = settings;
    return jsonEncode(map);
  }

  /// Deletes a single history entry from the specified game.
  String deleteHistoryEntryJson(String gameId, String entryId) {
    final map = _decodeMutableRoot();
    final hist = map['history'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['history'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final list = hist[gameId];
    if (list is List) {
      hist[gameId] = list
          .where((e) => !(e is Map<String, dynamic> && e['id'] == entryId))
          .toList(growable: false);
    }
    map['history'] = hist;
    return jsonEncode(map);
  }

  /// Clears a single game's active resumable snapshot.
  String clearActiveGameJson(String gameId) {
    final map = _decodeMutableRoot();
    final active = map['activeGames'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['activeGames'] as Map<String, dynamic>)
        : <String, dynamic>{};
    active[gameId] = null;
    map['activeGames'] = active;
    return jsonEncode(map);
  }

  /// Creates a website-compatible JSON backup payload matching `storage.js`.
  String toBackupExportJson() {
    final data = _decodeMutableRoot();
    return const JsonEncoder.withIndent('  ').convert({
      'app': kAppName,
      'version': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    });
  }

  /// Validates and extracts `vaibhav_games_data_v1` JSON from a backup file.
  static ({bool ok, String? storeJson, int totalGames, String? error})
      parseBackupImport(String text) {
    try {
      final parsed = jsonDecode(text);
      if (parsed is! Map<String, dynamic>) {
        return (
          ok: false,
          storeJson: null,
          totalGames: 0,
          error: 'Invalid Vaibhav Games backup file.',
        );
      }
      final rawData = parsed.containsKey('data') ? parsed['data'] : parsed;
      if (rawData is! Map<String, dynamic>) {
        return (
          ok: false,
          storeJson: null,
          totalGames: 0,
          error: 'Backup file is missing a valid data object.',
        );
      }
      const sections = [
        'stats',
        'history',
        'preferences',
        'settings',
        'activeGames',
      ];
      final hasAny = sections.any((key) => rawData[key] is Map<String, dynamic>);
      if (!hasAny) {
        return (
          ok: false,
          storeJson: null,
          totalGames: 0,
          error: 'Backup file does not contain Vaibhav Games data.',
        );
      }
      var total = 0;
      final hist = rawData['history'];
      if (hist is Map<String, dynamic>) {
        for (final game in kAllGames) {
          final list = hist[game.id];
          if (list is List) total += list.length;
        }
      }
      return (
        ok: true,
        storeJson: jsonEncode(rawData),
        totalGames: total,
        error: null,
      );
    } catch (_) {
      return (
        ok: false,
        storeJson: null,
        totalGames: 0,
        error: 'Could not parse JSON backup file.',
      );
    }
  }

  /// Finds a raw history entry JSON map (including `moves`, `initialBoard`, etc.)
  /// for native replay viewing.
  Map<String, dynamic>? findHistoryEntryRaw(String gameId, String entryId) {
    final map = _decodeMutableRoot();
    final hist = map['history'];
    if (hist is Map<String, dynamic>) {
      final list = hist[gameId];
      if (list is List) {
        for (final item in list) {
          if (item is Map<String, dynamic> && item['id']?.toString() == entryId) {
            return Map<String, dynamic>.from(item);
          }
        }
      }
    }
    return null;
  }

  /// Returns raw active game snapshot map for native game resume.
  Map<String, dynamic>? activeGameRaw(String gameId) {
    final map = _decodeMutableRoot();
    final active = map['activeGames'];
    if (active is Map<String, dynamic> && active[gameId] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(active[gameId] as Map<String, dynamic>);
    }
    return null;
  }

  /// Returns the Tic-Tac-Toe (or generic) persistent scoreboard map.
  ({int x, int o, int draw}) scoreboardFor(String gameId) {
    final map = _decodeMutableRoot();
    final st = map['stats'];
    if (st is Map<String, dynamic> && st[gameId] is Map<String, dynamic>) {
      final sb = (st[gameId] as Map<String, dynamic>)['scoreboard'];
      if (sb is Map<String, dynamic>) {
        return (
          x: (sb['X'] as num?)?.toInt() ?? 0,
          o: (sb['O'] as num?)?.toInt() ?? 0,
          draw: (sb['draw'] as num?)?.toInt() ?? 0,
        );
      }
    }
    return (x: 0, o: 0, draw: 0);
  }

  String saveActiveGameJson(String gameId, Map<String, dynamic>? activeState) {
    final map = _decodeMutableRoot();
    final active = map['activeGames'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['activeGames'] as Map<String, dynamic>)
        : <String, dynamic>{};
    active[gameId] = activeState;
    map['activeGames'] = active;
    return jsonEncode(map);
  }

  String saveGamePreferencesJson(String gameId, Map<String, dynamic> prefsPatch) {
    final map = _decodeMutableRoot();
    final prefs = map['preferences'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['preferences'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final current = prefs[gameId] is Map<String, dynamic>
        ? Map<String, dynamic>.from(prefs[gameId] as Map<String, dynamic>)
        : <String, dynamic>{};
    current.addAll(prefsPatch);
    prefs[gameId] = current;
    map['preferences'] = prefs;
    return jsonEncode(map);
  }

  String setScoreboardJson(String gameId, {required int x, required int o, required int draw}) {
    final map = _decodeMutableRoot();
    final st = map['stats'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['stats'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final gs = st[gameId] is Map<String, dynamic>
        ? Map<String, dynamic>.from(st[gameId] as Map<String, dynamic>)
        : _emptyGameStatsMap(gameId);
    gs['scoreboard'] = {'X': x < 0 ? 0 : x, 'O': o < 0 ? 0 : o, 'draw': draw < 0 ? 0 : draw};
    st[gameId] = gs;
    map['stats'] = st;
    return jsonEncode(map);
  }

  /// Records a completed game using the exact `storage.js` / Glicko-2 schema.
  ({String storeJson, Map<String, dynamic>? ratingChange, Map<String, dynamic> entry})
      recordCompletedGameJson(
    String gameId, {
    required String mode,
    String? difficulty,
    String? variant,
    String? humanSide,
    String? winnerSide,
    required String outcomeForUser,
    required String endReason,
    required String resultLabel,
    required int moveCount,
    required List<String> moves,
    Object? initialBoard,
    Object? finalBoard,
    required int startedAt,
    int? endedAt,
  }) {
    final map = _decodeMutableRoot();
    final st = map['stats'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['stats'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final gs = st[gameId] is Map<String, dynamic>
        ? Map<String, dynamic>.from(st[gameId] as Map<String, dynamic>)
        : _emptyGameStatsMap(gameId);

    final now = endedAt ?? DateTime.now().millisecondsSinceEpoch;
    final durationMs = (now - startedAt) < 0 ? 0 : (now - startedAt);
    final normMode = mode == 'pvp' ? 'pvp' : 'ai';
    final normDiff = normMode == 'ai'
        ? (kDifficultyLevels.contains(difficulty) ? difficulty! : '4')
        : null;

    gs['gamesPlayed'] = ((gs['gamesPlayed'] as num?)?.toInt() ?? 0) + 1;
    gs['totalMoves'] = ((gs['totalMoves'] as num?)?.toInt() ?? 0) + moveCount;
    gs['totalDurationMs'] =
        ((gs['totalDurationMs'] as num?)?.toInt() ?? 0) + durationMs;
    gs['lastPlayedAt'] = now;
    if (endReason == 'resignation') {
      gs['resignations'] = ((gs['resignations'] as num?)?.toInt() ?? 0) + 1;
    }

    final byMode = gs['byMode'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(gs['byMode'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final aiBucket = byMode['ai'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(byMode['ai'] as Map<String, dynamic>)
        : {'played': 0, 'wins': 0, 'losses': 0, 'draws': 0};
    final pvpBucket = byMode['pvp'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(byMode['pvp'] as Map<String, dynamic>)
        : {'played': 0, 'p1Wins': 0, 'p2Wins': 0, 'draws': 0};

    final byDifficulty = gs['byDifficulty'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(gs['byDifficulty'] as Map<String, dynamic>)
        : <String, dynamic>{};

    Map<String, dynamic>? ratingChange;
    if (normMode == 'ai' && normDiff != null) {
      aiBucket['played'] = ((aiBucket['played'] as num?)?.toInt() ?? 0) + 1;
      final dBucket = byDifficulty[normDiff] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              byDifficulty[normDiff] as Map<String, dynamic>,
            )
          : {'played': 0, 'wins': 0, 'losses': 0, 'draws': 0};
      dBucket['played'] = ((dBucket['played'] as num?)?.toInt() ?? 0) + 1;

      var curStreak = (gs['currentStreak'] as num?)?.toInt() ?? 0;
      var bestStreak = (gs['bestStreak'] as num?)?.toInt() ?? 0;
      double playerScore;
      if (outcomeForUser == 'win') {
        gs['wins'] = ((gs['wins'] as num?)?.toInt() ?? 0) + 1;
        aiBucket['wins'] = ((aiBucket['wins'] as num?)?.toInt() ?? 0) + 1;
        dBucket['wins'] = ((dBucket['wins'] as num?)?.toInt() ?? 0) + 1;
        curStreak += 1;
        if (curStreak > bestStreak) bestStreak = curStreak;
        playerScore = 1.0;
      } else if (outcomeForUser == 'loss') {
        gs['losses'] = ((gs['losses'] as num?)?.toInt() ?? 0) + 1;
        aiBucket['losses'] = ((aiBucket['losses'] as num?)?.toInt() ?? 0) + 1;
        dBucket['losses'] = ((dBucket['losses'] as num?)?.toInt() ?? 0) + 1;
        curStreak = 0;
        playerScore = 0.0;
      } else {
        gs['draws'] = ((gs['draws'] as num?)?.toInt() ?? 0) + 1;
        aiBucket['draws'] = ((aiBucket['draws'] as num?)?.toInt() ?? 0) + 1;
        dBucket['draws'] = ((dBucket['draws'] as num?)?.toInt() ?? 0) + 1;
        playerScore = 0.5;
      }
      gs['currentStreak'] = curStreak;
      gs['bestStreak'] = bestStreak;
      byDifficulty[normDiff] = dBucket;

      final playerRating = gs['rating'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(gs['rating'] as Map<String, dynamic>)
          : {
              'rating': kDefaultRating,
              'rd': kDefaultRd,
              'vol': kDefaultVolatility,
              'games': 0,
              'peakRating': kDefaultRating,
            };
      final engineRatings = gs['engineRatings'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              gs['engineRatings'] as Map<String, dynamic>,
            )
          : <String, dynamic>{};
      final engineRating = engineRatings[normDiff] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              engineRatings[normDiff] as Map<String, dynamic>,
            )
          : {
              'rating':
                  Glicko2Helper.initialEngineRating(gameId, normDiff).toDouble(),
              'rd': kDefaultEngineRd,
              'vol': kDefaultVolatility,
              'games': 0,
            };

      final updated = Glicko2Helper.updatePair(
        playerRating: playerRating,
        engineRating: engineRating,
        playerScore: playerScore,
        timestamp: now,
      );
      gs['rating'] = updated.player;
      engineRatings[normDiff] = updated.engine;
      gs['engineRatings'] = engineRatings;
      ratingChange = updated.ratingChange;

      final rHist = gs['ratingHistory'] is List
          ? List<dynamic>.from(gs['ratingHistory'] as List)
          : <dynamic>[];
      rHist.add({
        'ts': now,
        'rating': ratingChange['playerAfter'],
        'rd': ratingChange['playerRdAfter'],
        'delta': ratingChange['playerDelta'],
        'diff': normDiff,
        'outcome': outcomeForUser,
      });
      if (rHist.length > kMaxRatingHistory) {
        gs['ratingHistory'] = rHist.sublist(rHist.length - kMaxRatingHistory);
      } else {
        gs['ratingHistory'] = rHist;
      }
    } else {
      pvpBucket['played'] = ((pvpBucket['played'] as num?)?.toInt() ?? 0) + 1;
      if (outcomeForUser == 'p1_win') {
        pvpBucket['p1Wins'] = ((pvpBucket['p1Wins'] as num?)?.toInt() ?? 0) + 1;
      } else if (outcomeForUser == 'p2_win') {
        pvpBucket['p2Wins'] = ((pvpBucket['p2Wins'] as num?)?.toInt() ?? 0) + 1;
      } else {
        pvpBucket['draws'] = ((pvpBucket['draws'] as num?)?.toInt() ?? 0) + 1;
      }
    }
    byMode['ai'] = aiBucket;
    byMode['pvp'] = pvpBucket;
    gs['byMode'] = byMode;
    gs['byDifficulty'] = byDifficulty;

    if (variant != null && variant.isNotEmpty) {
      final byVariant = gs['byVariant'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(gs['byVariant'] as Map<String, dynamic>)
          : <String, dynamic>{};
      final vb = byVariant[variant] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              byVariant[variant] as Map<String, dynamic>,
            )
          : {
              'played': 0,
              'aiPlayed': 0,
              'wins': 0,
              'losses': 0,
              'draws': 0,
              'pvpPlayed': 0,
              'p1Wins': 0,
              'p2Wins': 0,
              'pvpDraws': 0,
            };
      vb['played'] = ((vb['played'] as num?)?.toInt() ?? 0) + 1;
      if (normMode == 'ai') {
        vb['aiPlayed'] = ((vb['aiPlayed'] as num?)?.toInt() ?? 0) + 1;
        if (outcomeForUser == 'win') {
          vb['wins'] = ((vb['wins'] as num?)?.toInt() ?? 0) + 1;
        } else if (outcomeForUser == 'loss') {
          vb['losses'] = ((vb['losses'] as num?)?.toInt() ?? 0) + 1;
        } else {
          vb['draws'] = ((vb['draws'] as num?)?.toInt() ?? 0) + 1;
        }
      } else {
        vb['pvpPlayed'] = ((vb['pvpPlayed'] as num?)?.toInt() ?? 0) + 1;
        if (outcomeForUser == 'p1_win') {
          vb['p1Wins'] = ((vb['p1Wins'] as num?)?.toInt() ?? 0) + 1;
        } else if (outcomeForUser == 'p2_win') {
          vb['p2Wins'] = ((vb['p2Wins'] as num?)?.toInt() ?? 0) + 1;
        } else {
          vb['pvpDraws'] = ((vb['pvpDraws'] as num?)?.toInt() ?? 0) + 1;
        }
      }
      byVariant[variant] = vb;
      gs['byVariant'] = byVariant;
    }

    st[gameId] = gs;
    map['stats'] = st;

    final entry = <String, dynamic>{
      'id': '${now.toRadixString(36)}-${(moveCount * 31 + durationMs).toRadixString(36)}',
      'game': gameId,
      'variant': variant,
      'mode': normMode,
      'difficulty': normDiff,
      'humanSide': humanSide,
      'winnerSide': winnerSide,
      'outcomeForUser': outcomeForUser,
      'endReason': endReason,
      'resultLabel': resultLabel,
      'moveCount': moveCount,
      'moves': moves.length > 1000 ? moves.sublist(0, 1000) : moves,
      'initialBoard': initialBoard,
      'finalBoard': finalBoard,
      'startedAt': startedAt,
      'endedAt': now,
      'durationMs': durationMs,
      'ratingChange': ratingChange,
    };

    final hist = map['history'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(map['history'] as Map<String, dynamic>)
        : <String, dynamic>{};
    final list = hist[gameId] is List
        ? List<dynamic>.from(hist[gameId] as List)
        : <dynamic>[];
    list.insert(0, entry);
    hist[gameId] = list.length > kMaxHistoryPerGame
        ? list.sublist(0, kMaxHistoryPerGame)
        : list;
    map['history'] = hist;

    return (storeJson: jsonEncode(map), ratingChange: ratingChange, entry: entry);
  }

  static Map<String, dynamic> _emptyGameStatsMap(String gameId) {
    final engineRatings = <String, dynamic>{};
    for (final diff in kDifficultyLevels) {
      engineRatings[diff] = {
        'rating': Glicko2Helper.initialEngineRating(gameId, diff).toDouble(),
        'rd': kDefaultEngineRd,
        'vol': kDefaultVolatility,
        'games': 0,
        'lastDelta': null,
        'updatedAt': null,
      };
    }
    return {
      'gamesPlayed': 0,
      'wins': 0,
      'losses': 0,
      'draws': 0,
      'resignations': 0,
      'totalMoves': 0,
      'totalDurationMs': 0,
      'currentStreak': 0,
      'bestStreak': 0,
      'lastPlayedAt': null,
      'rating': {
        'rating': kDefaultRating,
        'rd': kDefaultRd,
        'vol': kDefaultVolatility,
        'games': 0,
        'peakRating': kDefaultRating,
        'lastDelta': null,
        'updatedAt': null,
      },
      'engineRatings': engineRatings,
      'ratingHistory': <dynamic>[],
      if (gameId == 'tic-tac-toe') 'scoreboard': {'X': 0, 'O': 0, 'draw': 0},
    };
  }

  Map<String, dynamic> _decodeMutableRoot() {
    if (rawJson.trim().isNotEmpty) {
      try {
        final parsed = jsonDecode(rawJson);
        if (parsed is Map<String, dynamic>) {
          return Map<String, dynamic>.from(parsed);
        }
      } catch (_) {}
    }
    return <String, dynamic>{
      'stats': <String, dynamic>{},
      'history': <String, dynamic>{},
      'preferences': <String, dynamic>{},
      'settings': <String, dynamic>{},
      'activeGames': <String, dynamic>{},
    };
  }
}
