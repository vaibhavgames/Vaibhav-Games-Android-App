import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/chess/chess_engine.dart';
import 'package:vaibhav_games/src/games/chess/chess_pieces.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/service/wasm_ai_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

String? _computeFallbackChessMove(Map<String, Object?> args) {
  final g = ChessEngine.fromFen(args['fen'] as String);
  return ChessEngine.chooseFallbackMove(g, args['level'] as int)?.toUci();
}

class ChessScreen extends ConsumerStatefulWidget {
  const ChessScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends ConsumerState<ChessScreen> {
  late ChessGameState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late String _timeControl;
  late GameClockController _clock;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  bool _usingStockfish = false;
  bool _flipped = false;
  int? _selectedSq;
  List<ChessMove> _legalMoves = const [];
  int? _viewPly;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('chess')!;
  String get _aiColor => _humanColor == 'w' ? 'b' : 'w';

  @override
  void initState() {
    super.initState();
    _clock = GameClockController(
      onFlag: _onFlag,
      onLowTimeTick: () => ref.playGameSound(GameSoundType.lowTime),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _init();
  }

  void _init() {
    final store = ref.read(arcadeStoreProvider);
    final prefs = store.preferences['chess'] ?? const {};
    _mode = (widget.config.mode ?? prefs['mode']?.toString()) == 'pvp'
        ? 'pvp'
        : 'ai';
    _level = int.tryParse(
          widget.config.difficulty ?? prefs['difficulty']?.toString() ?? '4',
        ) ??
        4;
    _humanColor =
        (widget.config.color ?? prefs['humanColor']?.toString() ?? 'w') == 'b'
            ? 'b'
            : 'w';
    _flipped = _humanColor == 'b';
    _timeControl =
        widget.config.timeControl ?? prefs['timeControl']?.toString() ?? 'off';
    _clock.configure(timeControl: _timeControl, side1Key: 'w', side2Key: 'b');
    _state = ChessEngine.fromFen();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw('chess', widget.config.replayId!);
      final moves = entry?['moves'];
      if (moves is List) {
        for (final tok in moves) {
          final m = ChessEngine.parseUci(_state, tok.toString());
          if (m != null) ChessEngine.applyMove(_state, m);
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('chess');
      final moves = active?['moves'];
      if (moves is List) {
        for (final tok in moves) {
          final m = ChessEngine.parseUci(_state, tok.toString());
          if (m != null) ChessEngine.applyMove(_state, m);
        }
      } else if (active?['game'] is Map<String, dynamic>) {
        final fen = (active!['game'] as Map<String, dynamic>)['fen']?.toString();
        if (fen != null && fen.isNotEmpty) {
          _state = ChessEngine.fromFen(fen);
        }
      }
      _clock.restore(active?['clocks'] as Map<String, dynamic>?);
    }

    _refreshLegal();
    if (!_recorded && !_state.isOver) {
      if (_state.uciHistory.isNotEmpty) _clock.startTurn(_state.turn);
      if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
    }
  }

  @override
  void dispose() {
    _gen++;
    _clock.dispose();
    super.dispose();
  }

  void _refreshLegal() {
    _legalMoves = ChessEngine.legalMoves(_state);
  }

  void _onFlag(String loser) {
    if (_recorded || _state.isOver) return;
    _state.status = 'timeout';
    _state.winner = loser == 'w' ? 'b' : 'w';
    _finish();
  }

  void _newGame() {
    _gen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'w', side2Key: 'b');
    setState(() {
      _state = ChessEngine.fromFen();
      _selectedSq = null;
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
      _refreshLegal();
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('chess');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  Future<void> _tryMove(int from, int to) async {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;

    final options = _legalMoves.where((m) => m.from == from && m.to == to).toList();
    if (options.isEmpty) return;

    ChessMove chosen = options.first;
    if (options.length > 1) {
      final picked = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Promote pawn'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final pr in const ['Q', 'R', 'B', 'N'])
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.of(ctx).pop(pr),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: ChessPieceWidget(
                      color: _state.turn,
                      type: pr,
                      theme: ref.read(appSettingsProvider).pieceThemeFor('chess'),
                      size: 46,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      if (picked == null) return;
      chosen = options.firstWhere((m) => m.promotion == picked);
    }

    _commitMove(chosen);
  }

  void _commitMove(ChessMove m) {
    ChessEngine.applyMove(_state, m);
    AppHaptics.light(ref);
    if (_state.inCheck) {
      ref.playGameSound(GameSoundType.check);
    } else if (m.isCastleKing || m.isCastleQueen) {
      ref.playGameSound(GameSoundType.castle);
    } else if (m.promotion != null) {
      ref.playGameSound(GameSoundType.promote);
    } else if (m.isCapture) {
      ref.playGameSound(GameSoundType.capture);
    } else {
      ref.playGameSound(GameSoundType.move);
    }
    setState(() {
      _selectedSq = null;
      _refreshLegal();
    });
    _persist();
    if (_state.isOver) {
      _finish();
    } else {
      _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
      if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
    }
  }

  void _tapSquare(int sq) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;

    if (_selectedSq != null) {
      final hasMove = _legalMoves.any((m) => m.from == _selectedSq && m.to == sq);
      if (hasMove) {
        _tryMove(_selectedSq!, sq);
        return;
      }
    }
    final p = _state.board[sq];
    if (p != null && p.color == _state.turn) {
      AppHaptics.selection(ref);
      setState(() => _selectedSq = sq);
    } else {
      setState(() => _selectedSq = null);
    }
  }

  Future<void> _runAi() async {
    final g = ++_gen;
    final fen = _state.toFen();
    setState(() => _aiThinking = true);

    String? uci = await ref.read(wasmAiServiceProvider).chessBestMove(fen, _level);
    final usedSf = uci != null;
    uci ??= await compute(_computeFallbackChessMove, {
      'fen': fen,
      'level': _level,
    });
    if (!mounted || g != _gen || _state.isOver) return;
    setState(() {
      _aiThinking = false;
      _usingStockfish = usedSf;
    });
    final m = uci != null ? ChessEngine.parseUci(_state, uci) : null;
    if (m != null) {
      ChessEngine.applyMove(_state, m);
      ref.playGameSound(
        _state.inCheck
            ? GameSoundType.check
            : (m.isCapture ? GameSoundType.capture : GameSoundType.move),
      );
      setState(_refreshLegal);
      _persist();
      if (_state.isOver) {
        _finish();
      } else {
        _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
      }
    }
  }

  void _undo() {
    if (_viewPly != null || _state.uciHistory.isEmpty || _recorded) return;
    _gen++;
    final target = (_state.uciHistory.length - (_mode == 'ai' ? 2 : 1))
        .clamp(0, _state.uciHistory.length);
    setState(() {
      _state = ChessEngine.stateAtPly(_state.uciHistory, target);
      _selectedSq = null;
      _aiThinking = false;
      _refreshLegal();
    });
    _persist();
  }

  void _persist() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'chess',
      _state.isOver || _state.uciHistory.isEmpty
          ? null
          : {
              'mode': _mode,
              'difficulty': '$_level',
              'humanColor': _humanColor,
              'timeControl': _timeControl,
              'clocks': _clock.serialize(),
              'flipped': _flipped,
              'hasProgress': true,
              'isFinished': false,
              'moveCount': _state.uciHistory.length,
              'moves': _state.uciHistory,
              'game': {'fen': _state.toFen()},
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            },
    );
  }

  Future<void> _finish() async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('chess');

    final isDraw = _state.winner == null;
    final String outcome;
    final String title;
    final String subtitle;
    if (isDraw) {
      outcome = 'draw';
      title = 'Draw';
      subtitle = switch (_state.status) {
        'stalemate' => 'Stalemate',
        'draw_50' => '50-move rule',
        'draw_rep' => 'Threefold repetition',
        _ => 'Insufficient material',
      };
      ref.playGameSound(GameSoundType.draw);
    } else if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = switch (_state.status) {
        'timeout' => won ? 'Opponent ran out of time' : 'You ran out of time',
        'resign' => won ? 'Opponent resigned' : 'You resigned',
        _ => won
            ? 'Checkmate against Stockfish L$_level'
            : 'Checkmate by Stockfish L$_level',
      };
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'w' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'w' ? 'White' : 'Black'} Wins!';
      subtitle = _state.status;
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'chess',
      mode: _mode,
      difficulty: '$_level',
      humanSide: _humanColor,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: _state.status,
      resultLabel: title,
      moveCount: _state.uciHistory.length,
      moves: _state.uciHistory,
      startedAt: _startedAt,
    );
    if (!mounted) return;
    await showGameResultSheet(
      context,
      title: title,
      subtitle: subtitle,
      outcome: outcome,
      ratingChange: rc,
      moveCount: _state.uciHistory.length,
      onRematch: _newGame,
      onReview: () => setState(() => _viewPly = 0),
      onExport: () => ShareService.copyText(
        context,
        ChessEngine.toPgn(_state),
        message: 'PGN copied to clipboard',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final boardTheme = settings.boardTheme;
    final pieceTheme = settings.pieceThemeFor('chess');
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('chess');

    final display = _viewPly != null
        ? ChessEngine.stateAtPly(_state.uciHistory, _viewPly!)
        : _state;
    final cap = ChessEngine.capturedInfo(display);
    final targets = _viewPly == null && _selectedSq != null
        ? _legalMoves
            .where((m) => m.from == _selectedSq)
            .map((m) => m.to)
            .toSet()
        : <int>{};
    final lastUci =
        display.uciHistory.isNotEmpty ? display.uciHistory.last : null;
    final lastFrom = lastUci != null ? ChessEngine.parseSq(lastUci.substring(0, 2)) : null;
    final lastTo = lastUci != null ? ChessEngine.parseSq(lastUci.substring(2, 4)) : null;
    final checkKingSq =
        display.inCheck ? ChessEngine.findKing(display.board, display.turn) : -1;

    final topColor = _flipped ? 'w' : 'b';
    final botColor = _flipped ? 'b' : 'w';

    String scoreBadgeFor(String side) {
      final delta = side == 'w' ? cap.materialDelta : -cap.materialDelta;
      final lost = side == 'w' ? cap.bLost : cap.wLost;
      final parts = <String>[
        if (lost.isNotEmpty) lost.take(6).join(),
        if (delta > 0) '+$delta',
      ];
      return parts.join(' ');
    }

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.uciHistory.length}'
        : _state.isOver
            ? (_state.winner == null
                ? 'Draw (${_state.status})'
                : '${_state.winner == 'w' ? 'White' : 'Black'} wins!')
            : _aiThinking
                ? (_usingStockfish
                    ? 'Stockfish 19 (L$_level) thinking…'
                    : 'Chess AI (L$_level) thinking…')
                : display.inCheck
                    ? '${display.turn == 'w' ? 'White' : 'Black'} is in check!'
                    : '${display.turn == 'w' ? 'White' : 'Black'} to move';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Stockfish 19 • Level $_level • WASM'
          : 'Pass & Play • Native',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' && topColor == _aiColor
            ? 'Stockfish 19 (L$_level)'
            : (topColor == 'w' ? 'White' : 'Black'),
        swatchColor:
            topColor == 'w' ? const Color(0xFFF5F3F0) : const Color(0xFF1A1A1A),
        rating: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rating
            : (_mode == 'ai' ? stats.rating.rating : null),
        ratingRd: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rd
            : (_mode == 'ai' ? stats.rating.rd : null),
        scoreBadge: scoreBadgeFor(topColor),
        isActive: !_state.isOver && display.turn == topColor && _viewPly == null,
        isThinking: _aiThinking && topColor == _aiColor,
        clockMs: _clock.msFor(topColor),
        clockEnabled: _clock.isEnabled,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai' && botColor == _humanColor
            ? 'You (${botColor == 'w' ? 'White' : 'Black'})'
            : (botColor == 'w' ? 'White' : 'Black'),
        swatchColor:
            botColor == 'w' ? const Color(0xFFF5F3F0) : const Color(0xFF1A1A1A),
        rating: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rating
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rating : null),
        ratingRd: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rd
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rd : null),
        scoreBadge: scoreBadgeFor(botColor),
        isActive: !_state.isOver && display.turn == botColor && _viewPly == null,
        clockMs: _clock.msFor(botColor),
        clockEnabled: _clock.isEnabled,
      ),
      moves: _state.sanHistory,
      viewPly: _viewPly,
      onSelectPly: (p) => setState(() => _viewPly = p),
      onPrevMove: () {
        final cur = _viewPly ?? _state.uciHistory.length;
        if (cur > 0) setState(() => _viewPly = cur - 1);
      },
      onNextMove: () {
        if (_viewPly == null) return;
        final next = _viewPly! + 1;
        setState(() => _viewPly = next >= _state.uciHistory.length ? null : next);
      },
      onUndo: _undo,
      canUndo: _state.uciHistory.isNotEmpty && !_recorded && !_aiThinking,
      onFlip: () => setState(() => _flipped = !_flipped),
      onResign: () {
        _state.status = 'resign';
        _state.winner = _aiColor;
        _finish();
      },
      canResign: !_state.isOver && _state.uciHistory.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      menuItems: [
        GameMenuItem(
          icon: Icons.copy_rounded,
          title: 'Copy FEN',
          onTap: () => ShareService.copyText(
            context,
            display.toFen(),
            message: 'FEN copied to clipboard',
          ),
        ),
        GameMenuItem(
          icon: Icons.article_outlined,
          title: 'Copy PGN',
          onTap: () => ShareService.copyText(
            context,
            ChessEngine.toPgn(_state),
            message: 'PGN copied to clipboard',
          ),
        ),
      ],
      statusText: statusText,
      statusHighlight: display.inCheck || _state.isOver || _viewPly != null,
      statusColor: display.inCheck ? context.palette.red : null,
      board: AspectRatio(
        aspectRatio: 1,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
          ),
          itemCount: 64,
          itemBuilder: (ctx, visIdx) {
            final sq = _flipped ? 63 - visIdx : visIdx;
            final r = sq ~/ 8;
            final c = sq % 8;
            final isLight = (r + c) % 2 == 0;
            final p = display.board[sq];
            final isSel = _selectedSq == sq;
            final isLast = sq == lastFrom || sq == lastTo;
            final isTarget = targets.contains(sq);
            final isCheck = sq == checkKingSq;
            final showRank = visIdx % 8 == 0;
            final showFile = visIdx >= 56;
            final coordColor = isLight ? boardTheme.dark : boardTheme.light;

            final sqWidget = Container(
              color: isLight ? boardTheme.light : boardTheme.dark,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (isLast) ColoredBox(color: boardTheme.lastMove),
                  if (isSel)
                    ColoredBox(
                      color: const Color(0xFF14551E).withValues(alpha: 0.48),
                    ),
                  if (isCheck)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            Colors.red.withValues(alpha: 0.9),
                            Colors.red.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  if (showRank)
                    Positioned(
                      left: 2,
                      top: 1,
                      child: Text(
                        '${8 - r}',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: coordColor,
                        ),
                      ),
                    ),
                  if (showFile)
                    Positioned(
                      right: 2,
                      bottom: 0,
                      child: Text(
                        String.fromCharCode(97 + c),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: coordColor,
                        ),
                      ),
                    ),
                  if (p != null)
                    Padding(
                      padding: const EdgeInsets.all(2),
                      child: Draggable<int>(
                        data: sq,
                        maxSimultaneousDrags: _viewPly == null &&
                                !_aiThinking &&
                                !_state.isOver &&
                                p.color == _state.turn &&
                                (_mode == 'pvp' || p.color == _humanColor)
                            ? 1
                            : 0,
                        feedback: SizedBox(
                          width: 56,
                          height: 56,
                          child: ChessPieceWidget(
                            color: p.color,
                            type: p.type,
                            theme: pieceTheme,
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.35,
                          child: ChessPieceWidget(
                            color: p.color,
                            type: p.type,
                            theme: pieceTheme,
                          ),
                        ),
                        child: ChessPieceWidget(
                          color: p.color,
                          type: p.type,
                          theme: pieceTheme,
                        ),
                      ),
                    ),
                  if (isTarget)
                    Center(
                      child: Container(
                        width: p == null ? 15 : 44,
                        height: p == null ? 15 : 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p == null
                              ? const Color(0xFF14551E).withValues(alpha: 0.42)
                              : Colors.transparent,
                          border: p != null
                              ? Border.all(
                                  color:
                                      const Color(0xFF14551E).withValues(alpha: 0.55),
                                  width: 4,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            );

            return DragTarget<int>(
              onWillAcceptWithDetails: (d) =>
                  _legalMoves.any((m) => m.from == d.data && m.to == sq),
              onAcceptWithDetails: (d) => _tryMove(d.data, sq),
              builder: (_, _, _) => GestureDetector(
                onTap: () => _tapSquare(sq),
                child: sqWidget,
              ),
            );
          },
        ),
      ),
    );
  }
}
