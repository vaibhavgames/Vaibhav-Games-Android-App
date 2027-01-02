import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/tic_tac_toe/tic_tac_toe_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

class TicTacToeScreen extends ConsumerStatefulWidget {
  const TicTacToeScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends ConsumerState<TicTacToeScreen> {
  late TttState _state;
  late String _mode;
  late int _level;
  late String _humanSymbol;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  int? _viewPly;
  Timer? _aiTimer;

  GameMeta get _meta => findGameMeta('tic-tac-toe')!;
  String get _aiSymbol => _humanSymbol == 'X' ? 'O' : 'X';

  @override
  void initState() {
    super.initState();
    _initFromConfig();
  }

  void _initFromConfig() {
    final store = ref.read(arcadeStoreProvider);
    final prefs = store.preferences['tic-tac-toe'] ?? const {};
    _mode = (widget.config.mode ?? prefs['mode']?.toString()) == 'pvp'
        ? 'pvp'
        : 'ai';
    _level = int.tryParse(
          widget.config.difficulty ?? prefs['difficulty']?.toString() ?? '4',
        ) ??
        4;
    _humanSymbol = (widget.config.color ??
                prefs['humanSymbol']?.toString() ??
                'X') ==
            'O'
        ? 'O'
        : 'X';
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;
    _state = TttState();

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw(
        'tic-tac-toe',
        widget.config.replayId!,
      );
      final moves = entry?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final idx = TttEngine.parseMoveLabel(m.toString());
          if (idx != null) TttEngine.applyMove(_state, idx);
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('tic-tac-toe');
      final moves = active?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final idx = TttEngine.parseMoveLabel(m.toString());
          if (idx != null) TttEngine.applyMove(_state, idx);
        }
      }
    }

    if (!_recorded && _mode == 'ai' && _state.turn == _aiSymbol && !_state.isOver) {
      _scheduleAi();
    }
  }

  @override
  void dispose() {
    _aiTimer?.cancel();
    super.dispose();
  }

  void _newGame() {
    _aiTimer?.cancel();
    setState(() {
      _state = TttState();
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('tic-tac-toe');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiSymbol) {
      _scheduleAi();
    }
  }

  void _tapCell(int idx) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanSymbol) return;
    if (!TttEngine.applyMove(_state, idx)) return;

    AppHaptics.light(ref);
    ref.playGameSound(GameSoundType.move);
    setState(() {});
    _persistActive();

    if (_state.isOver) {
      _finishGame();
    } else if (_mode == 'ai' && _state.turn == _aiSymbol) {
      _scheduleAi();
    }
  }

  void _scheduleAi() {
    _aiTimer?.cancel();
    setState(() => _aiThinking = true);
    _aiTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted || _state.isOver) return;
      final move = TttEngine.chooseAiMove(_state, _level);
      setState(() => _aiThinking = false);
      if (move >= 0) {
        TttEngine.applyMove(_state, move);
        ref.playGameSound(GameSoundType.move);
        setState(() {});
        _persistActive();
        if (_state.isOver) _finishGame();
      }
    });
  }

  void _undo() {
    if (_viewPly != null || _state.history.isEmpty || _recorded) return;
    _aiTimer?.cancel();
    final steps = _mode == 'ai' && _state.history.length >= 2 && _state.turn == _humanSymbol
        ? 2
        : 1;
    final newLen = (_state.history.length - steps).clamp(0, _state.history.length);
    final moves = _state.history.sublist(0, newLen);
    final next = TttState();
    for (final m in moves) {
      TttEngine.applyMove(next, m);
    }
    setState(() {
      _state = next;
      _aiThinking = false;
    });
    _persistActive();
  }

  void _persistActive() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'tic-tac-toe',
      _state.isOver || _state.history.isEmpty
          ? null
          : {
              'mode': _mode,
              'difficulty': '$_level',
              'humanSymbol': _humanSymbol,
              'hasProgress': true,
              'isFinished': false,
              'moveCount': _state.history.length,
              'moves': _state.history.map(TttEngine.cellLabel).toList(),
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            },
    );
  }

  Future<void> _finishGame() async {
    if (_recorded) return;
    _recorded = true;
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('tic-tac-toe');

    final sb = ref.read(arcadeStoreProvider).scoreboardFor('tic-tac-toe');
    await notifier.setScoreboard(
      'tic-tac-toe',
      x: sb.x + (_state.winner == 'X' ? 1 : 0),
      o: sb.o + (_state.winner == 'O' ? 1 : 0),
      draw: sb.draw + (_state.isDraw ? 1 : 0),
    );

    final String outcome;
    final String title;
    final String subtitle;
    if (_state.isDraw) {
      outcome = 'draw';
      title = 'Draw';
      subtitle = 'Board filled with no three in a row';
      ref.playGameSound(GameSoundType.draw);
    } else if (_mode == 'ai') {
      final won = _state.winner == _humanSymbol;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = won
          ? 'You beat Minimax AI (Level $_level)'
          : 'Minimax AI (Level $_level) wins as ${_state.winner}';
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'X' ? 'p1_win' : 'p2_win';
      title = '${_state.winner} Wins!';
      subtitle = 'Local 2-player match';
      ref.playGameSound(GameSoundType.win);
    }

    final ratingChange = await notifier.recordCompletedGame(
      'tic-tac-toe',
      mode: _mode,
      difficulty: '$_level',
      humanSide: _humanSymbol,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: _state.isDraw ? 'draw' : 'three_in_a_row',
      resultLabel: title,
      moveCount: _state.history.length,
      moves: _state.history.map(TttEngine.cellLabel).toList(),
      startedAt: _startedAt,
    );

    if (!mounted) return;
    await showGameResultSheet(
      context,
      title: title,
      subtitle: subtitle,
      outcome: outcome,
      ratingChange: ratingChange,
      moveCount: _state.history.length,
      onRematch: _newGame,
      onReview: () => setState(() => _viewPly = 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final settings = ref.watch(appSettingsProvider);
    final stats = store.statsFor('tic-tac-toe');
    final sb = store.scoreboardFor('tic-tac-toe');
    final pieceTheme = settings.pieceThemeFor('tic-tac-toe');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final moveLabels = _state.history.map(TttEngine.cellLabel).toList();
    final lastMove = display.history.isNotEmpty ? display.history.last : null;

    final topSym = _humanSymbol == 'X' ? 'O' : 'X';
    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.isDraw
            ? 'Draw!'
            : _state.winner != null
                ? '${_state.winner} wins!'
                : _aiThinking
                    ? 'Minimax Level $_level thinking…'
                    : '${_state.turn} to move';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Minimax • Level $_level • Dart'
          : 'Pass & Play • Dart',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' ? 'Minimax AI (L$_level)' : 'Player $topSym',
        swatchColor: topSym == 'X' ? palette.accent : palette.red,
        rating: _mode == 'ai' ? stats.engineRatings['$_level']?.rating : null,
        ratingRd: _mode == 'ai' ? stats.engineRatings['$_level']?.rd : null,
        scoreBadge: '$topSym: ${topSym == 'X' ? sb.x : sb.o}',
        isActive: !_state.isOver && display.turn == topSym && _viewPly == null,
        isThinking: _aiThinking,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai' ? 'You ($_humanSymbol)' : 'Player $_humanSymbol',
        swatchColor: _humanSymbol == 'X' ? palette.accent : palette.red,
        rating: _mode == 'ai' ? stats.rating.rating : null,
        ratingRd: _mode == 'ai' ? stats.rating.rd : null,
        scoreBadge:
            '$_humanSymbol: ${_humanSymbol == 'X' ? sb.x : sb.o} • D: ${sb.draw}',
        isActive:
            !_state.isOver && display.turn == _humanSymbol && _viewPly == null,
      ),
      moves: moveLabels,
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
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      statusText: statusText,
      statusHighlight: _state.isOver || _viewPly != null,
      board: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: 9,
              itemBuilder: (ctx, i) {
                final val = display.board[i];
                final isWin = display.winLine?.contains(i) ?? false;
                final isLast = lastMove == i;
                return Material(
                  color: isWin
                      ? palette.green.withValues(alpha: 0.24)
                      : isLast
                          ? palette.accent.withValues(alpha: 0.14)
                          : palette.surfaceDeep,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _tapCell(i),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isWin
                              ? palette.green
                              : (isLast
                                  ? palette.accent.withValues(alpha: 0.5)
                                  : palette.borderSubtle),
                          width: isWin ? 2.4 : 1,
                        ),
                      ),
                      child: Center(
                        child: val == null
                            ? const SizedBox.shrink()
                            : _TttPiece(
                                symbol: val,
                                theme: pieceTheme,
                                accent: palette.accent,
                                red: palette.red,
                              ),
                      ),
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

class _TttPiece extends StatelessWidget {
  const _TttPiece({
    required this.symbol,
    required this.theme,
    required this.accent,
    required this.red,
  });

  final String symbol;
  final String theme;
  final Color accent;
  final Color red;

  static String _hex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  @override
  Widget build(BuildContext context) {
    final isX = symbol == 'X';
    final color = theme == 'neon'
        ? (isX ? const Color(0xFF00E5FF) : const Color(0xFFFF4081))
        : (isX ? accent : red);
    if (theme == 'letter') {
      return Text(
        symbol,
        style: TextStyle(
          fontSize: 54,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      );
    }
    final hex = _hex(color);
    final svg = switch (theme) {
      'brush' => isX
          ? '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M13 15c11 10 25 23 39 36" stroke="$hex" stroke-width="9" stroke-linecap="round"/><path d="M51 13c-12 12-26 24-38 38" stroke="$hex" stroke-width="8.2" stroke-linecap="round" opacity="0.92"/></svg>'
          : '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M33 11c-14 0-23 9-22 22 1 13 10 21 23 20 13-1 21-10 20-23-1-12-9-19-21-19z" stroke="$hex" stroke-width="8.6" stroke-linecap="round" stroke-linejoin="round"/></svg>',
      'minimal' => isX
          ? '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M18 18L46 46M46 18L18 46" stroke="$hex" stroke-width="4" stroke-linecap="square"/></svg>'
          : '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><circle cx="32" cy="32" r="17" stroke="$hex" stroke-width="4"/></svg>',
      'neon' => isX
          ? '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M15 15L49 49M49 15L15 49" stroke="$hex" stroke-width="7.5" stroke-linecap="round"/></svg>'
          : '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><circle cx="32" cy="32" r="19" stroke="$hex" stroke-width="7.5"/></svg>',
      _ => isX
          ? '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M16 16L48 48M48 16L16 48" stroke="$hex" stroke-width="8.5" stroke-linecap="round"/></svg>'
          : '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><circle cx="32" cy="32" r="18" stroke="$hex" stroke-width="8.5"/></svg>',
    };
    return DecoratedBox(
      decoration: theme == 'neon'
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 18,
                  spreadRadius: -4,
                ),
              ],
            )
          : const BoxDecoration(),
      child: SvgPicture.string(svg, width: 66, height: 66, fit: BoxFit.contain),
    );
  }
}
