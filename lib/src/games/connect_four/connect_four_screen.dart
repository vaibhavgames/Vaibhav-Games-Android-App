import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/connect_four/connect_four_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

int _computeC4Move(Map<String, Object?> args) {
  final state = ConnectFourState();
  final hist = (args['history'] as List).cast<int>();
  for (final c in hist) {
    ConnectFourEngine.applyMove(state, c);
  }
  return ConnectFourEngine.chooseAiMove(state, args['level'] as int);
}

class ConnectFourScreen extends ConsumerStatefulWidget {
  const ConnectFourScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<ConnectFourScreen> createState() => _ConnectFourScreenState();
}

class _ConnectFourScreenState extends ConsumerState<ConnectFourScreen> {
  late ConnectFourState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late String _timeControl;
  late GameClockController _clock;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  int? _viewPly;
  int _searchGen = 0;

  GameMeta get _meta => findGameMeta('connect-four')!;
  String get _aiColor => _humanColor == 'r' ? 'y' : 'r';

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
    final prefs = store.preferences['connect-four'] ?? const {};
    _mode = (widget.config.mode ?? prefs['mode']?.toString()) == 'pvp'
        ? 'pvp'
        : 'ai';
    _level = int.tryParse(
          widget.config.difficulty ?? prefs['difficulty']?.toString() ?? '4',
        ) ??
        4;
    _humanColor =
        (widget.config.color ?? prefs['humanColor']?.toString() ?? 'r') == 'y'
            ? 'y'
            : 'r';
    _timeControl =
        widget.config.timeControl ?? prefs['timeControl']?.toString() ?? 'off';
    _clock.configure(timeControl: _timeControl, side1Key: 'r', side2Key: 'y');
    _state = ConnectFourState();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw(
        'connect-four',
        widget.config.replayId!,
      );
      final moves = entry?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final col = int.tryParse(m.toString().replaceAll(RegExp(r'\D'), ''));
          if (col != null) {
            ConnectFourEngine.applyMove(
              _state,
              col > 6 ? col - 1 : col,
            );
          }
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('connect-four');
      final moves = active?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final col = int.tryParse(m.toString());
          if (col != null) ConnectFourEngine.applyMove(_state, col);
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
    _searchGen++;
    _clock.dispose();
    super.dispose();
  }

  void _onFlag(String loser) {
    if (_recorded || _state.isOver) return;
    _state.winner = loser == 'r' ? 'y' : 'r';
    _finish(reason: 'timeout');
  }

  void _newGame() {
    _searchGen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'r', side2Key: 'y');
    setState(() {
      _state = ConnectFourState();
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('connect-four');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _drop(int col) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;
    if (!ConnectFourEngine.applyMove(_state, col)) return;

    AppHaptics.light(ref);
    ref.playGameSound(GameSoundType.drop);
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
    final gen = ++_searchGen;
    setState(() => _aiThinking = true);
    final move = await compute(_computeC4Move, {
      'history': List<int>.from(_state.history),
      'level': _level,
    });
    if (!mounted || gen != _searchGen || _state.isOver) return;
    setState(() => _aiThinking = false);
    if (move >= 0 && ConnectFourEngine.applyMove(_state, move)) {
      ref.playGameSound(GameSoundType.drop);
      setState(() {});
      _persist();
      if (_state.isOver) {
        _finish();
      } else {
        _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
      }
    }
  }

  void _undo() {
    if (_viewPly != null || _state.history.isEmpty || _recorded) return;
    _searchGen++;
    final steps =
        _mode == 'ai' && _state.history.length >= 2 && _state.turn == _humanColor
            ? 2
            : 1;
    final sub = _state.history
        .sublist(0, (_state.history.length - steps).clamp(0, _state.history.length));
    final next = ConnectFourState();
    for (final c in sub) {
      ConnectFourEngine.applyMove(next, c);
    }
    setState(() {
      _state = next;
      _aiThinking = false;
    });
    _persist();
  }

  void _persist() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'connect-four',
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
              'moves': _state.history.map((c) => '$c').toList(),
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            },
    );
  }

  Future<void> _finish({String reason = 'connect_four'}) async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('connect-four');

    final String outcome;
    final String title;
    final String subtitle;
    if (_state.isDraw) {
      outcome = 'draw';
      title = 'Draw';
      subtitle = 'Board is completely full';
      ref.playGameSound(GameSoundType.draw);
    } else if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = reason == 'timeout'
          ? (won ? 'Opponent ran out of time' : 'You ran out of time')
          : (won
              ? 'You beat Solver Level $_level'
              : 'Solver Level $_level connected four');
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      final name = _state.winner == 'r' ? 'Red' : 'Yellow';
      outcome = _state.winner == 'r' ? 'p1_win' : 'p2_win';
      title = '$name Wins!';
      subtitle = reason == 'timeout' ? 'Time expired' : 'Four in a row';
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'connect-four',
      mode: _mode,
      difficulty: '$_level',
      humanSide: _humanColor,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: _state.isDraw ? 'draw' : reason,
      resultLabel: title,
      moveCount: _state.history.length,
      moves: _state.history.map((c) => '${c + 1}').toList(),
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
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('connect-four');
    final pieceTheme = ref.watch(appSettingsProvider).pieceThemeFor('connect-four');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final topColor = _humanColor == 'r' ? 'y' : 'r';

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.isDraw
            ? 'Draw!'
            : _state.winner != null
                ? '${_state.winner == 'r' ? 'Red' : 'Yellow'} wins!'
                : _aiThinking
                    ? 'Bitboard Solver Level $_level thinking…'
                    : '${_state.turn == 'r' ? 'Red' : 'Yellow'} to drop';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Solver • Level $_level • Dart'
          : 'Pass & Play • Dart',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' ? 'Solver AI (L$_level)' : (topColor == 'r' ? 'Red' : 'Yellow'),
        swatchColor: topColor == 'r' ? const Color(0xFFE13D3D) : const Color(0xFFF2C938),
        rating: _mode == 'ai' ? stats.engineRatings['$_level']?.rating : null,
        ratingRd: _mode == 'ai' ? stats.engineRatings['$_level']?.rd : null,
        isActive: !_state.isOver && display.turn == topColor && _viewPly == null,
        isThinking: _aiThinking,
        clockMs: _clock.msFor(topColor),
        clockEnabled: _clock.isEnabled,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai'
            ? 'You (${_humanColor == 'r' ? 'Red' : 'Yellow'})'
            : (_humanColor == 'r' ? 'Red' : 'Yellow'),
        swatchColor: _humanColor == 'r' ? const Color(0xFFE13D3D) : const Color(0xFFF2C938),
        rating: _mode == 'ai' ? stats.rating.rating : null,
        ratingRd: _mode == 'ai' ? stats.rating.rd : null,
        isActive:
            !_state.isOver && display.turn == _humanColor && _viewPly == null,
        clockMs: _clock.msFor(_humanColor),
        clockEnabled: _clock.isEnabled,
      ),
      moves: _state.history.map((c) => 'C${c + 1}').toList(),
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
        aspectRatio: 7 / 6,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF1A4B9C),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF12336E), width: 2.5),
            ),
            child: Column(
              children: [
                for (var r = 0; r < ConnectFourState.rows; r++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < ConnectFourState.cols; c++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _drop(c),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: _C4Disc(
                                  side: display.at(r, c),
                                  isWin: display.winCells?.contains(
                                        r * ConnectFourState.cols + c,
                                      ) ??
                                      false,
                                  emptyColor: palette.surfaceDeep,
                                  theme: pieceTheme,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _C4Disc extends StatelessWidget {
  const _C4Disc({
    required this.side,
    required this.isWin,
    required this.emptyColor,
    required this.theme,
  });

  final String? side;
  final bool isWin;
  final Color emptyColor;
  final String theme;

  @override
  Widget build(BuildContext context) {
    final isRed = side == 'r';
    final fill = side == null
        ? emptyColor
        : (isRed ? const Color(0xFFE13D3D) : const Color(0xFFF2C938));
    final borderColor = isWin
        ? Colors.white
        : side == null
            ? const Color(0xFF0E2958)
            : (isRed ? const Color(0xFF9E1F1F) : const Color(0xFFAD8B0E));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        gradient: side != null && theme == 'glass'
            ? RadialGradient(
                center: const Alignment(-0.32, -0.36),
                colors: [
                  Colors.white.withValues(alpha: 0.78),
                  fill,
                  fill.withValues(alpha: 0.82),
                ],
              )
            : side != null && theme == 'classic'
                ? RadialGradient(
                    center: const Alignment(-0.25, -0.25),
                    colors: [
                      Color.lerp(fill, Colors.white, 0.22)!,
                      fill,
                      Color.lerp(fill, Colors.black, 0.14)!,
                    ],
                  )
                : null,
        border: Border.all(
          color: borderColor,
          width: isWin ? 3.0 : (theme == 'flat' ? 1.0 : 1.8),
        ),
        boxShadow: isWin
            ? [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.7),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: side == null
          ? null
          : switch (theme) {
              'letter' => Center(
                  child: Text(
                    isRed ? 'R' : 'Y',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: isRed ? Colors.white : const Color(0xFF3A2C00),
                    ),
                  ),
                ),
              'pattern' => Center(
                  child: Icon(
                    isRed ? Icons.star_rounded : Icons.circle_outlined,
                    size: isRed ? 20 : 17,
                    color: isRed ? Colors.white : const Color(0xFF3A2C00),
                  ),
                ),
              'classic' => Center(
                  child: FractionallySizedBox(
                    widthFactor: 0.68,
                    heightFactor: 0.68,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (isRed
                                  ? const Color(0xFF8C1919)
                                  : const Color(0xFFA68107))
                              .withValues(alpha: 0.55),
                          width: 1.8,
                        ),
                      ),
                    ),
                  ),
                ),
              _ => null,
            },
    );
  }
}
