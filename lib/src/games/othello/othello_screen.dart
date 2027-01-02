import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/othello/othello_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

int _computeOthelloMove(Map<String, Object?> args) {
  final board = (args['board'] as List).cast<String?>();
  final state = OthelloState(board: board, turn: args['turn'] as String);
  return OthelloEngine.chooseAiMove(state, args['level'] as int);
}

class OthelloScreen extends ConsumerStatefulWidget {
  const OthelloScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<OthelloScreen> createState() => _OthelloScreenState();
}

class _OthelloScreenState extends ConsumerState<OthelloScreen> {
  late OthelloState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late String _timeControl;
  late GameClockController _clock;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  int? _viewPly;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('othello')!;
  String get _aiColor => _humanColor == 'b' ? 'w' : 'b';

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
    final prefs = store.preferences['othello'] ?? const {};
    _mode = (widget.config.mode ?? prefs['mode']?.toString()) == 'pvp'
        ? 'pvp'
        : 'ai';
    _level = int.tryParse(
          widget.config.difficulty ?? prefs['difficulty']?.toString() ?? '4',
        ) ??
        4;
    _humanColor =
        (widget.config.color ?? prefs['humanColor']?.toString() ?? 'b') == 'w'
            ? 'w'
            : 'b';
    _timeControl =
        widget.config.timeControl ?? prefs['timeControl']?.toString() ?? 'off';
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    _state = OthelloState();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw(
        'othello',
        widget.config.replayId!,
      );
      final moves = entry?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final s = m.toString();
          if (s == 'pass') {
            OthelloEngine.passTurn(_state);
          } else {
            final sq = OthelloEngine.parseCoord(s);
            if (sq != null) OthelloEngine.applyMove(_state, sq);
          }
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('othello');
      final moves = active?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final s = m.toString();
          if (s == 'pass') {
            OthelloEngine.passTurn(_state);
          } else {
            final sq = OthelloEngine.parseCoord(s);
            if (sq != null) OthelloEngine.applyMove(_state, sq);
          }
        }
      }
      _clock.restore(active?['clocks'] as Map<String, dynamic>?);
    }

    if (!_recorded && !_state.isOver) {
      if (_state.history.isNotEmpty) _clock.startTurn(_state.turn);
      if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
    }
  }

  @override
  void dispose() {
    _gen++;
    _clock.dispose();
    super.dispose();
  }

  void _onFlag(String loser) {
    if (_recorded || _state.isOver) return;
    _state.winner = loser == 'b' ? 'w' : 'b';
    _finish(reason: 'timeout');
  }

  void _newGame() {
    _gen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    setState(() {
      _state = OthelloState();
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('othello');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _tapSquare(int sq) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;
    if (!OthelloEngine.applyMove(_state, sq)) return;

    AppHaptics.light(ref);
    ref.playGameSound(GameSoundType.capture);
    setState(() {});
    _persist();
    if (_state.isOver) {
      _finish();
    } else {
      _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
      if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
    }
  }

  Future<void> _runAi() async {
    final g = ++_gen;
    setState(() => _aiThinking = true);
    final sq = await compute(_computeOthelloMove, {
      'board': List<String?>.from(_state.board),
      'turn': _state.turn,
      'level': _level,
    });
    if (!mounted || g != _gen || _state.isOver) return;
    setState(() => _aiThinking = false);
    if (sq >= 0 && OthelloEngine.applyMove(_state, sq)) {
      ref.playGameSound(GameSoundType.capture);
      setState(() {});
      _persist();
      if (_state.isOver) {
        _finish();
      } else {
        _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
        if (_state.turn == _aiColor) _runAi();
      }
    }
  }

  void _undo() {
    if (_viewPly != null || _state.history.isEmpty || _recorded) return;
    _gen++;
    final target = (_state.history.length - (_mode == 'ai' ? 2 : 1))
        .clamp(0, _state.history.length);
    setState(() {
      _state = _state.stateAtPly(target);
      _aiThinking = false;
    });
    _persist();
  }

  void _persist() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'othello',
      _state.isOver || _state.history.isEmpty
          ? null
          : {
              'mode': _mode,
              'difficulty': '$_level',
              'humanColor': _humanColor,
              'timeControl': _timeControl,
              'clocks': _clock.serialize(),
              'hasProgress': true,
              'isFinished': false,
              'moveCount': _state.history.length,
              'moves': _state.history,
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            },
    );
  }

  Future<void> _finish({String reason = 'disc_count'}) async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('othello');
    final cnt = _state.counts();

    final String outcome;
    final String title;
    final String subtitle;
    if (_state.isDraw) {
      outcome = 'draw';
      title = 'Draw';
      subtitle = 'Final score ${cnt.black}–${cnt.white}';
      ref.playGameSound(GameSoundType.draw);
    } else if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = reason == 'timeout'
          ? (won ? 'Opponent ran out of time' : 'You ran out of time')
          : 'Black ${cnt.black} – White ${cnt.white}';
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'b' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'b' ? 'Black' : 'White'} Wins!';
      subtitle = 'Black ${cnt.black} – White ${cnt.white}';
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'othello',
      mode: _mode,
      difficulty: '$_level',
      humanSide: _humanColor,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: _state.isDraw ? 'draw' : reason,
      resultLabel: title,
      moveCount: _state.history.length,
      moves: _state.history,
      startedAt: _startedAt,
    );
    if (!mounted) return;
    await showGameResultSheet(
      context,
      title: title,
      subtitle: subtitle,
      outcome: outcome,
      ratingChange: rc,
      moveCount: _state.history.length,
      onRematch: _newGame,
      onReview: () => setState(() => _viewPly = 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(arcadeStoreProvider);
    final settings = ref.watch(appSettingsProvider);
    final stats = store.statsFor('othello');
    final pieceTheme = settings.pieceThemeFor('othello');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final cnt = display.counts();
    final legal = _viewPly == null && !_state.isOver
        ? OthelloEngine.legalMoves(display.board, display.turn).toSet()
        : <int>{};
    final topColor = _humanColor == 'b' ? 'w' : 'b';
    final lastMove = display.history.reversed.firstWhere(
      (m) => m != 'pass',
      orElse: () => '',
    );
    final lastSq = lastMove.isNotEmpty ? OthelloEngine.parseCoord(lastMove) : null;

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.isDraw
            ? 'Draw (${cnt.black}–${cnt.white})'
            : _state.winner != null
                ? '${_state.winner == 'b' ? 'Black' : 'White'} wins (${cnt.black}–${cnt.white})'
                : _aiThinking
                    ? 'Othello AI Level $_level thinking…'
                    : '${_state.turn == 'b' ? 'Black' : 'White'} to move';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Alpha-Beta • Level $_level • Dart'
          : 'Pass & Play • Dart',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai'
            ? 'Othello AI (L$_level)'
            : (topColor == 'b' ? 'Black' : 'White'),
        swatchColor: topColor == 'b' ? const Color(0xFF1A1A1A) : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' ? stats.engineRatings['$_level']?.rating : null,
        ratingRd: _mode == 'ai' ? stats.engineRatings['$_level']?.rd : null,
        scoreBadge: '${topColor == 'b' ? cnt.black : cnt.white}',
        isActive: !_state.isOver && display.turn == topColor && _viewPly == null,
        isThinking: _aiThinking,
        clockMs: _clock.msFor(topColor),
        clockEnabled: _clock.isEnabled,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai'
            ? 'You (${_humanColor == 'b' ? 'Black' : 'White'})'
            : (_humanColor == 'b' ? 'Black' : 'White'),
        swatchColor:
            _humanColor == 'b' ? const Color(0xFF1A1A1A) : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' ? stats.rating.rating : null,
        ratingRd: _mode == 'ai' ? stats.rating.rd : null,
        scoreBadge: '${_humanColor == 'b' ? cnt.black : cnt.white}',
        isActive:
            !_state.isOver && display.turn == _humanColor && _viewPly == null,
        clockMs: _clock.msFor(_humanColor),
        clockEnabled: _clock.isEnabled,
      ),
      moves: _state.history,
      viewPly: _viewPly,
      onSelectPly: (p) => setState(() => _viewPly = p),
      onPrevMove: () {
        final cur = _viewPly ?? _state.history.length;
        if (cur > 0) setState(() => _viewPly = cur - 1);
      },
      onNextMove: () {
        if (_viewPly == null) return;
        final next = _viewPly! + 1;
        setState(() => _viewPly = next >= _state.history.length ? null : next);
      },
      onUndo: _undo,
      canUndo: _state.history.isNotEmpty && !_recorded && !_aiThinking,
      onResign: () {
        _state.winner = _aiColor;
        _finish(reason: 'resignation');
      },
      canResign: !_state.isOver && _state.history.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      statusText: statusText,
      statusHighlight: _state.isOver || _viewPly != null,
      board: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF144D2E),
              borderRadius: BorderRadius.circular(10),
            ),
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                crossAxisSpacing: 1.5,
                mainAxisSpacing: 1.5,
              ),
              itemCount: 64,
              itemBuilder: (ctx, sq) {
                final disc = display.board[sq];
                final isLegal = legal.contains(sq);
                final isLast = lastSq == sq;
                return GestureDetector(
                  onTap: () => _tapSquare(sq),
                  child: Container(
                    color: isLast
                        ? const Color(0xFF3E8E5A)
                        : const Color(0xFF237446),
                    child: Center(
                      child: disc != null
                          ? _OthelloDisc(side: disc, theme: pieceTheme)
                          : isLegal
                              ? Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: display.turn == 'b'
                                        ? Colors.black.withValues(alpha: 0.35)
                                        : Colors.white.withValues(alpha: 0.45),
                                  ),
                                )
                              : null,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _OthelloDisc extends StatelessWidget {
  const _OthelloDisc({required this.side, required this.theme});

  final String side;
  final String theme;

  @override
  Widget build(BuildContext context) {
    final isBlack = side == 'b';
    final bg = switch (theme) {
      'wood' => isBlack ? const Color(0xFF3E2414) : const Color(0xFFECD2A4),
      'contrast' =>
        isBlack ? const Color(0xFF0F172A) : const Color(0xFFFEF3C7),
      'flat' => isBlack ? const Color(0xFF1E2024) : const Color(0xFFF3F2EE),
      _ => isBlack ? const Color(0xFF171717) : const Color(0xFFF6F4EF),
    };
    final border = switch (theme) {
      'contrast' =>
        isBlack ? const Color(0xFF38BDF8) : const Color(0xFFB45309),
      'wood' => isBlack ? const Color(0xFF8C5A2B) : const Color(0xFF9C7240),
      _ => isBlack ? const Color(0xFF060606) : const Color(0xFF9C9991),
    };
    return FractionallySizedBox(
      widthFactor: 0.85,
      heightFactor: 0.85,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bg,
          gradient: theme == 'classic'
              ? RadialGradient(
                  center: const Alignment(-0.3, -0.35),
                  colors: isBlack
                      ? const [Color(0xFF525252), Color(0xFF121212)]
                      : const [Color(0xFFFFFFFF), Color(0xFFDDD8CE)],
                )
              : null,
          border: Border.all(
            color: border,
            width: theme == 'contrast' ? 2.8 : (theme == 'wood' ? 1.8 : 1.2),
          ),
          boxShadow: theme == 'flat'
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.36),
                    blurRadius: 3,
                    offset: const Offset(0, 1.5),
                  ),
                ],
        ),
        child: theme == 'letter'
            ? Center(
                child: Text(
                  isBlack ? 'B' : 'W',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: isBlack ? Colors.white : Colors.black,
                  ),
                ),
              )
            : theme == 'wood'
                ? Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.68,
                      heightFactor: 0.68,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isBlack
                                ? const Color(0xFF6B4220)
                                : const Color(0xFFB8925A),
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  )
                : theme == 'contrast'
                    ? Center(
                        child: FractionallySizedBox(
                          widthFactor: 0.45,
                          heightFactor: 0.45,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isBlack
                                    ? const Color(0xFF0284C7)
                                    : const Color(0xFFF59E0B),
                                width: 2.0,
                              ),
                            ),
                          ),
                        ),
                      )
                    : null,
      ),
    );
  }
}
