import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaibhav_games/src/model/app_settings.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/model/home_layout.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

void main() {
  test('contains all 8 games from vaibhavgames.github.io', () {
    final ids = kAllGames.map((g) => g.id).toSet();
    expect(ids, {
      'chess',
      'arimaa',
      'draughts',
      'tic-tac-toe',
      'othello',
      'connect-four',
      'shogi',
      'go',
    });
  });

  test('includes all 10 board themes and 3 sound packs from website', () {
    expect(
      VaibhavBoardTheme.values.map((t) => t.id).toList(),
      [
        'brown',
        'green',
        'blue',
        'purple',
        'slate',
        'wood',
        'maple',
        'ocean',
        'newspaper',
        'obsidian',
      ],
    );
    expect(VaibhavBoardTheme.fromId('newspaper').label, 'Print');
    expect(VaibhavBoardTheme.fromId('unknown'), VaibhavBoardTheme.brown);

    expect(
      VaibhavSoundPack.values.map((p) => p.id).toList(),
      ['standard', 'wood', 'minimal'],
    );
    expect(VaibhavSoundPack.fromId('wood'), VaibhavSoundPack.wood);
    expect(VaibhavSoundPack.fromId('invalid'), VaibhavSoundPack.standard);
  });

  test('every game defines piece themes and AppSettings resolves defaults/overrides', () {
    for (final game in kAllGames) {
      expect(game.pieceThemes, isNotEmpty, reason: '${game.id} missing pieceThemes');
      expect(
        game.pieceThemes.any((t) => t.value == game.defaultPieceTheme),
        isTrue,
        reason: '${game.id} defaultPieceTheme not in pieceThemes',
      );
    }

    const defaults = AppSettings();
    expect(defaults.pieceThemeFor('chess'), 'cburnett');
    expect(defaults.pieceThemeFor('shogi'), 'english');
    expect(defaults.pieceThemeFor('go'), 'classic');

    final custom = defaults.copyWith(
      pieceThemes: {'chess': 'merida', 'shogi': 'invalid_theme'},
    );
    expect(custom.pieceThemeFor('chess'), 'merida');
    expect(custom.pieceThemeFor('shogi'), 'english');
  });

  test('Glicko2Helper formats provisional and established ratings', () {
    expect(Glicko2Helper.formatRating(1500, 500), '1500?');
    expect(Glicko2Helper.formatRating(1642.4, 90), '1642');
    expect(Glicko2Helper.formatDelta(12), '+12');
    expect(Glicko2Helper.formatDelta(-8), '-8');
    expect(Glicko2Helper.formatDelta(null), '');
    expect(Glicko2Helper.initialEngineRating('chess', '8'), 3190);
  });

  test('GameLaunchConfig builds query strings for supported games', () {
    const chess = GameLaunchConfig(
      gameId: 'chess',
      mode: 'ai',
      difficulty: '8',
      timeControl: '3+2',
      color: 'b',
    );
    expect(chess.toQueryString(), 'mode=ai&level=8&color=b&clock=3%2B2');

    const arimaa = GameLaunchConfig(
      gameId: 'arimaa',
      mode: 'ai',
      difficulty: '5',
      timeControl: '5+0',
    );
    expect(arimaa.toQueryString(), 'mode=ai&level=5');

    const replay = GameLaunchConfig(gameId: 'go', replayId: 'abc123');
    expect(replay.toQueryString(), 'replay=abc123');
  });

  test('ArcadeStore parses stats, ratings, history, active games, and KPIs', () {
    final raw = jsonEncode({
      'stats': {
        'chess': {
          'gamesPlayed': 4,
          'wins': 3,
          'losses': 1,
          'draws': 0,
          'totalMoves': 120,
          'totalDurationMs': 600000,
          'rating': {
            'rating': 1620.2,
            'rd': 98.0,
            'vol': 0.08,
            'games': 4,
            'peakRating': 1640.0,
            'lastDelta': 18,
          },
          'ratingHistory': [
            {'ts': 1000, 'rating': 1500, 'rd': 350, 'delta': 0},
            {'ts': 2000, 'rating': 1620, 'rd': 98, 'delta': 18},
          ],
        },
      },
      'history': {
        'chess': [
          {
            'id': 'g1',
            'mode': 'ai',
            'difficulty': '4',
            'outcomeForUser': 'win',
            'resultLabel': 'Checkmate',
            'moveCount': 32,
            'endedAt': 2000,
            'durationMs': 150000,
            'ratingChange': {'playerDelta': 18},
          },
        ],
      },
      'activeGames': {
        'go': {
          'hasProgress': true,
          'isFinished': false,
          'mode': 'ai',
          'difficulty': '3',
          'variant': '9x9',
          'moves': ['D4', 'Q16', 'D16'],
        },
      },
      'preferences': {
        'go': {'variant': '9x9', 'soundEnabled': true},
      },
    });

    final store = ArcadeStore.fromRawJson(raw);
    expect(store.aggregate.gamesPlayed, 4);
    expect(store.aggregate.winRatePercent, 75);
    expect(store.aggregate.activeGamesCount, 1);
    expect(store.statsFor('chess').rating.formatted, '1620');
    expect(store.statsFor('chess').rating.peakRating, 1640.0);
    expect(store.history.length, 1);
    expect(store.history.first.ratingDelta, 18);
    expect(store.activeGames['go']?.moveCount, 3);

    // Deleting history entry removes it cleanly.
    final afterDelete = ArcadeStore.fromRawJson(
      store.deleteHistoryEntryJson('chess', 'g1'),
    );
    expect(afterDelete.history, isEmpty);

    // Sound sync updates every game preference bucket.
    final muted = ArcadeStore.fromRawJson(store.applySoundEnabledJson(false));
    for (final game in kAllGames) {
      expect(muted.preferences[game.id]?['soundEnabled'], isFalse);
    }

    // Export & re-import round trip preserves data.
    final exported = store.toBackupExportJson();
    final imported = ArcadeStore.parseBackupImport(exported);
    expect(imported.ok, isTrue);
    expect(imported.totalGames, 1);
    expect(
      ArcadeStore.fromRawJson(imported.storeJson).statsFor('chess').wins,
      3,
    );
  });

  test('ArcadeStore rejects invalid backup JSON', () {
    expect(ArcadeStore.parseBackupImport('not json').ok, isFalse);
    expect(ArcadeStore.parseBackupImport('{"foo":"bar"}').ok, isFalse);
  });

  test('HomeSectionPref round-trips order/toggles and appends new sections', () {
    final custom = [
      const HomeSectionPref(id: HomeSectionId.games, enabled: true),
      const HomeSectionPref(id: HomeSectionId.quickPairing, enabled: false),
    ];
    final encoded = HomeSectionPref.encodeList(custom);
    final decoded = HomeSectionPref.decodeList(encoded);

    expect(decoded.first.id, HomeSectionId.games);
    expect(decoded.first.enabled, isTrue);
    expect(decoded[1].id, HomeSectionId.quickPairing);
    expect(decoded[1].enabled, isFalse);
    expect(decoded.length, HomeSectionId.values.length);
    expect(HomeSectionPref.decodeList('bad json'), HomeSectionPref.defaults);
  });
}
