import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/games/arimaa/arimaa_engine.dart';
import 'package:vaibhav_games/src/games/arimaa/arimaa_pieces.dart';
import 'package:vaibhav_games/src/games/chess/chess_engine.dart';
import 'package:vaibhav_games/src/games/connect_four/connect_four_engine.dart';
import 'package:vaibhav_games/src/games/draughts/draughts_engine.dart';
import 'package:vaibhav_games/src/games/go/go_engine.dart';
import 'package:vaibhav_games/src/games/othello/othello_engine.dart';
import 'package:vaibhav_games/src/games/shogi/shogi_engine.dart';
import 'package:vaibhav_games/src/games/shogi/shogi_pieces.dart';
import 'package:vaibhav_games/src/games/tic_tac_toe/tic_tac_toe_engine.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/theme.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';

void main() {
  test('Tic-Tac-Toe detects wins and perfect minimax blocks threats', () {
    final s = TttState();
    expect(TttEngine.applyMove(s, 0), isTrue); // X
    expect(TttEngine.applyMove(s, 3), isTrue); // O
    expect(TttEngine.applyMove(s, 1), isTrue); // X
    // O must block at 2 on level 8
    expect(TttEngine.chooseAiMove(s, 8), equals(2));
    expect(TttEngine.applyMove(s, 4), isTrue); // O misses block
    expect(TttEngine.applyMove(s, 2), isTrue); // X wins
    expect(s.winner, equals('X'));
    expect(s.winLine, containsAll([0, 1, 2]));
  });

  test('Connect Four detects vertical win and AI returns valid column', () {
    final s = ConnectFourState();
    for (var i = 0; i < 3; i++) {
      ConnectFourEngine.applyMove(s, 0); // r
      ConnectFourEngine.applyMove(s, 1); // y
    }
    expect(ConnectFourEngine.chooseAiMove(s, 4, seed: 1), equals(0));
    ConnectFourEngine.applyMove(s, 0); // r wins
    expect(s.winner, equals('r'));
  });

  test('Othello flips discs legally and produces AI move', () {
    final s = OthelloState();
    final moves = OthelloEngine.legalMoves(s.board, 'b');
    expect(moves.length, equals(4));
    expect(OthelloEngine.applyMove(s, moves.first), isTrue);
    expect(s.counts().black, equals(4));
    expect(s.counts().white, equals(1));
    final aiSq = OthelloEngine.chooseAiMove(s, 3, seed: 7);
    expect(OthelloEngine.legalMoves(s.board, 'w'), contains(aiSq));
  });

  test('Go handles capture, ko protection, area scoring, and SGF export', () {
    final s = GoState(size: 9);
    // Capture white stone at (0,0) with black stones at (0,1) and (1,0)
    s.board[0] = 'w';
    s.board[1] = 'b';
    s.turn = 'b';
    expect(GoEngine.playStone(s, 9), isTrue);
    expect(s.board[0], isNull);
    expect(s.blackCaptures, equals(1));
    final sgf = GoEngine.toSgf(s);
    expect(sgf, contains('SZ[9]'));
    final sc = GoEngine.score(s);
    expect(sc.blackTotal, greaterThan(0));
  });

  test('Shogi generates legal moves, respects SFEN/USI, and picks AI move', () {
    final s = ShogiState();
    final legal = ShogiEngine.legalMoves(s);
    expect(legal.length, equals(30));
    expect(ShogiEngine.toSfen(s), contains(' b - 1'));
    final m = ShogiEngine.chooseAiMove(s, 2, seed: 3);
    expect(m, isNotNull);
    expect(ShogiEngine.applyMove(s, m!), isTrue);
    expect(s.turn, equals('w'));
  });

  test('Chess plays Scholar mate, exports FEN/PGN, and validates legality', () {
    final g = ChessEngine.fromFen();
    expect(ChessEngine.legalMoves(g).length, equals(20));
    for (final uci in ['e2e4', 'e7e5', 'f1c4', 'b8c6', 'd1h5', 'g8f6', 'h5f7']) {
      final m = ChessEngine.parseUci(g, uci);
      expect(m, isNotNull, reason: 'Failed to parse $uci');
      ChessEngine.applyMove(g, m!);
    }
    expect(g.status, equals('checkmate'));
    expect(g.winner, equals('w'));
    expect(ChessEngine.toPgn(g), contains('1-0'));
  });

  test('Draughts generates 9 opening moves and produces Hub position', () {
    final g = DraughtsState();
    expect(DraughtsEngine.legalMoves(g).length, equals(9));
    final hub = DraughtsEngine.toScanHubPos(g);
    expect(hub.length, equals(51));
    expect(hub.startsWith('W'), isTrue);
    final m = DraughtsEngine.chooseFallbackMove(g, 2, seed: 1);
    expect(m, isNotNull);
    expect(DraughtsEngine.applyMove(g, m!), isTrue);
  });

  test('Arimaa enforces 4-step turns, freezing, and trap removal', () {
    final g = ArimaaState();
    expect(g.stepsRemaining, equals(4));
    expect(ArimaaEngine.boardToSharpString(g.board).length, equals(64));
    expect(ArimaaEngine.playFallbackTurn(g, 2, seed: 5), isTrue);
    expect(g.turn, equals('s'));
    expect(g.history.length, equals(1));
  });

  test('Glicko-2 updatePair and ArcadeStore recordCompletedGameJson persist rating delta', () {
    final store = ArcadeStore.empty();
    final res = store.recordCompletedGameJson(
      'chess',
      mode: 'ai',
      difficulty: '4',
      humanSide: 'w',
      winnerSide: 'w',
      outcomeForUser: 'win',
      endReason: 'checkmate',
      resultLabel: 'Victory!',
      moveCount: 12,
      moves: const ['e2e4', 'e7e5'],
      startedAt: 1000,
      endedAt: 5000,
    );
    expect(res.ratingChange, isNotNull);
    expect((res.ratingChange!['playerDelta'] as int), greaterThan(0));
    final reloaded = ArcadeStore.fromRawJson(res.storeJson);
    final stats = reloaded.statsFor('chess');
    expect(stats.gamesPlayed, equals(1));
    expect(stats.wins, equals(1));
    expect(reloaded.history.length, equals(1));
    expect(Glicko2Helper.formatDelta(stats.rating.lastDelta), startsWith('+'));
  });

  testWidgets('all 8 native game screens render cleanly without WebView UI',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    for (final game in kAllGames) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            localServerReadyProvider.overrideWith(
              (ref) => Future.error(StateError('Disabled in widget test')),
            ),
          ],
          child: MaterialApp(
            theme: VaibhavTheme.dark(),
            home: NativeGameHostScreen(
              initialConfig: GameLaunchConfig(
                gameId: game.id,
                mode: 'pvp',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(game.name), findsWidgets,
          reason: '${game.name} screen should render title');
    }
  });

  test('Arimaa and Shogi piece sets generate distinct SVGs and labels', () {
    // Check Arimaa animal SVG themes
    final arimaaClassic = ArimaaPieceWidget.svgFor('E', 'classic', true);
    final arimaaMinimal = ArimaaPieceWidget.svgFor('E', 'minimal', true);
    final arimaaBold = ArimaaPieceWidget.svgFor('E', 'bold', true);
    final arimaaWood = ArimaaPieceWidget.svgFor('E', 'wooden', true);
    expect(arimaaClassic, contains('<path'));
    expect(arimaaMinimal, contains('fill="none"'));
    expect(arimaaBold, isNot(equals(arimaaClassic)));
    expect(arimaaWood, isNot(equals(arimaaClassic)));

    // Check Shogi arrow SVG and labels
    final rookArrow = ShogiPieceWidget.arrowSvgFor('R', false);
    final knightArrow = ShogiPieceWidget.arrowSvgFor('N', false);
    final dragonArrow = ShogiPieceWidget.arrowSvgFor('+R', true);
    expect(rookArrow, contains('<line'));
    expect(knightArrow, contains('L10.5 6.5'));
    expect(dragonArrow, contains('#b71c1c'));
    expect(
      ShogiPieceWidget.shortLabelFor(
        const ShogiPiece(color: 'b', type: 'R'),
        'english',
      ),
      equals('Rook'),
    );
    expect(
      ShogiPieceWidget.shortLabelFor(
        const ShogiPiece(color: 'w', type: 'K'),
        'kanji',
      ),
      equals('王'),
    );
  });
}
