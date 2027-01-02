import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/arimaa/arimaa_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/service/wasm_ai_service.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

const Map<int, ({int maxDepth, double maxTime, int randDelta})> _sharpLevels = {
  1: (maxDepth: 4, maxTime: 0.04, randDelta: 120),
  2: (maxDepth: 4, maxTime: 0.08, randDelta: 60),
  3: (maxDepth: 8, maxTime: 0.14, randDelta: 35),
  4: (maxDepth: 8, maxTime: 0.25, randDelta: 20),
  5: (maxDepth: 12, maxTime: 0.40, randDelta: 12),
  6: (maxDepth: 12, maxTime: 0.65, randDelta: 6),
  7: (maxDepth: 16, maxTime: 1.00, randDelta: 2),
  8: (maxDepth: 96, maxTime: 1.60, randDelta: 0),
};

class ArimaaScreen extends ConsumerStatefulWidget {
  const ArimaaScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<ArimaaScreen> createState() => _ArimaaScreenState();
}

class _ArimaaScreenState extends ConsumerState<ArimaaScreen> {
  late ArimaaState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  bool _flipped = false;
  int? _selectedSq;
  int? _pushEnemySq;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('arimaa')!;
  String get _aiColor => _humanColor == 'g' ? 's' : 'g';

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final store = ref.read(arcadeStoreProvider);
    final prefs = store.preferences['arimaa'] ?? const {};
    _mode = (widget.config.mode ?? prefs['mode']?.toString()) == 'pvp'
        ? 'pvp'
        : 'ai';
    _level = int.tryParse(
          widget.config.difficulty ?? prefs['difficulty']?.toString() ?? '4',
        ) ??
        4;
    _humanColor =
        (widget.config.color ?? prefs['humanColor']?.toString() ?? 'g') == 's'
            ? 's'
            : 'g';
    _flipped = _humanColor == 's';
    _state = ArimaaState();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;

    if (!_recorded && _mode == 'ai' && _state.turn == _aiColor) {
      _runAi();
    }
  }

  @override
  void dispose() {
    _gen++;
    super.dispose();
  }

  void _newGame() {
    _gen++;
    setState(() {
      _state = ArimaaState();
      _selectedSq = null;
      _pushEnemySq = null;
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('arimaa');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _tapSquare(int sq) {
    if (_aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;

    // Completing a push destination
    if (_selectedSq != null && _pushEnemySq != null) {
      if (ArimaaEngine.applyPush(_state, _selectedSq!, _pushEnemySq!, sq)) {
        AppHaptics.light(ref);
        ref.playGameSound(GameSoundType.capture);
        final turnChanged = _state.stepsUsed == 0;
        setState(() {
          _selectedSq = null;
          _pushEnemySq = null;
        });
        if (_state.isOver) {
          _finish();
        } else if (turnChanged && _mode == 'ai' && _state.turn == _aiColor) {
          _runAi();
        }
        return;
      }
      setState(() => _pushEnemySq = null);
    }

    if (_selectedSq != null) {
      if (ArimaaEngine.pushableEnemies(_state, _selectedSq!).contains(sq)) {
        AppHaptics.selection(ref);
        setState(() => _pushEnemySq = sq);
        return;
      }
      if (ArimaaEngine.applyStep(_state, _selectedSq!, sq)) {
        AppHaptics.light(ref);
        ref.playGameSound(GameSoundType.move);
        final turnChanged = _state.stepsUsed == 0;
        setState(() {
          _selectedSq = turnChanged ? null : sq;
          _pushEnemySq = null;
        });
        if (_state.isOver) {
          _finish();
        } else if (turnChanged && _mode == 'ai' && _state.turn == _aiColor) {
          _runAi();
        }
        return;
      }
    }

    final p = _state.board[sq];
    if (p != null &&
        p.color == _state.turn &&
        !ArimaaEngine.isFrozen(_state.board, sq)) {
      AppHaptics.selection(ref);
      setState(() {
        _selectedSq = sq;
        _pushEnemySq = null;
      });
    } else {
      setState(() {
        _selectedSq = null;
        _pushEnemySq = null;
      });
    }
  }

  void _endTurn() {
    if (!ArimaaEngine.endTurn(_state)) return;
    AppHaptics.selection(ref);
    ref.playGameSound(GameSoundType.tap);
    setState(() {
      _selectedSq = null;
      _pushEnemySq = null;
    });
    if (_state.isOver) {
      _finish();
    } else if (_mode == 'ai' && _state.turn == _aiColor) {
      _runAi();
    }
  }

  void _undoTurn() {
    if (_state.stepsUsed == 0 || _aiThinking) return;
    ArimaaEngine.undoTurn(_state);
    setState(() {
      _selectedSq = null;
      _pushEnemySq = null;
    });
  }

  Future<void> _runAi() async {
    final g = ++_gen;
    setState(() => _aiThinking = true);
    final cfg = _sharpLevels[_level] ?? _sharpLevels[4]!;
    final boardStr = ArimaaEngine.boardToSharpString(_state.board);
    final moveStr = await ref.read(wasmAiServiceProvider).arimaaSearch(
          boardStr: boardStr,
          pla: _state.turn == 'g' ? 1 : 0,
          turnNumber: _state.turnNumber,
          maxDepth: cfg.maxDepth,
          maxTime: cfg.maxTime,
          randDelta: cfg.randDelta,
          seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
        );
    if (!mounted || g != _gen || _state.isOver) return;

    var applied = 0;
    if (moveStr != null) {
      applied = ArimaaEngine.applySharpMoveString(_state, moveStr);
    }
    if (applied == 0) {
      ArimaaEngine.playFallbackTurn(_state, _level);
    }
    setState(() => _aiThinking = false);
    ref.playGameSound(GameSoundType.move);
    if (_state.isOver) _finish();
  }

  Future<void> _finish() async {
    if (_recorded) return;
    _recorded = true;
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('arimaa');

    final String outcome;
    final String title;
    final String subtitle;
    if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = _state.endReason ?? 'Game complete';
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'g' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'g' ? 'Gold' : 'Silver'} Wins!';
      subtitle = _state.endReason ?? 'Game complete';
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'arimaa',
      mode: _mode,
      difficulty: '$_level',
      humanSide: _humanColor,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: _state.endReason ?? 'finished',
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
      onReview: () {},
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final boardTheme = settings.boardTheme;
    final pieceTheme = settings.pieceThemeFor('arimaa');
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('arimaa');
    final topColor = _flipped ? 'g' : 's';
    final botColor = _flipped ? 's' : 'g';

    final stepTargets = _selectedSq != null && _pushEnemySq == null
        ? ArimaaEngine.stepTargets(_state, _selectedSq!).toSet()
        : <int>{};
    final pushTargets = _selectedSq != null && _pushEnemySq == null
        ? ArimaaEngine.pushableEnemies(_state, _selectedSq!).toSet()
        : <int>{};
    final pushDests = _pushEnemySq != null
        ? ArimaaEngine.neighbors(_pushEnemySq!)
            .where((n) => _state.board[n] == null)
            .toSet()
        : <int>{};

    final statusText = _state.isOver
        ? '${_state.winner == 'g' ? 'Gold' : 'Silver'} wins (${_state.endReason})!'
        : _aiThinking
            ? 'bot_sharp (L$_level) thinking…'
            : _pushEnemySq != null
                ? 'Select empty square to push enemy piece'
                : '${_state.turn == 'g' ? 'Gold' : 'Silver'} • ${_state.stepsRemaining} step${_state.stepsRemaining == 1 ? '' : 's'} left';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'bot_sharp • Level $_level • WASM'
          : '4-Step Turns • Pass & Play',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' && topColor == _aiColor
            ? 'bot_sharp (L$_level)'
            : (topColor == 'g' ? 'Gold' : 'Silver'),
        swatchColor: topColor == 'g'
            ? const Color(0xFFD59120)
            : const Color(0xFFB8BCC2),
        rating: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rating
            : (_mode == 'ai' ? stats.rating.rating : null),
        ratingRd: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rd
            : (_mode == 'ai' ? stats.rating.rd : null),
        isActive: !_state.isOver && _state.turn == topColor,
        isThinking: _aiThinking && topColor == _aiColor,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai' && botColor == _humanColor
            ? 'You (${botColor == 'g' ? 'Gold' : 'Silver'})'
            : (botColor == 'g' ? 'Gold' : 'Silver'),
        swatchColor: botColor == 'g'
            ? const Color(0xFFD59120)
            : const Color(0xFFB8BCC2),
        rating: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rating
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rating : null),
        ratingRd: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rd
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rd : null),
        scoreBadge: 'Steps: ${_state.stepsUsed}/4',
        isActive: !_state.isOver && _state.turn == botColor,
      ),
      extraBoardBottom: !_state.isOver && _state.stepsUsed > 0
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _undoTurn,
                    icon: const Icon(Icons.undo_rounded, size: 17),
                    label: const Text('Reset Turn'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: ArimaaEngine.boardChanged(_state) ? _endTurn : null,
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('End Turn'),
                  ),
                ],
              ),
            )
          : null,
      moves: _state.history,
      onUndo: _undoTurn,
      canUndo: _state.stepsUsed > 0 && !_aiThinking,
      onFlip: () => setState(() => _flipped = !_flipped),
      onResign: () {
        _state.winner = _aiColor;
        _state.endReason = 'resignation';
        _finish();
      },
      canResign: !_state.isOver && _state.history.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      statusText: statusText,
      statusHighlight: _pushEnemySq != null || _state.isOver,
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
            final isTrap = ArimaaState.traps.contains(sq);
            final p = _state.board[sq];
            final isSel = _selectedSq == sq || _pushEnemySq == sq;
            final isStep = stepTargets.contains(sq) || pushDests.contains(sq);
            final isPush = pushTargets.contains(sq);
            final frozen = p != null && ArimaaEngine.isFrozen(_state.board, sq);

            return GestureDetector(
              onTap: () => _tapSquare(sq),
              child: Container(
                decoration: BoxDecoration(
                  color: isSel
                      ? const Color(0xFF8AA845)
                      : isTrap
                          ? const Color(0xFF8B4B4B)
                          : (isLight ? boardTheme.light : boardTheme.dark),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.1),
                    width: 0.5,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isTrap && p == null)
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    if (p != null)
                      _ArimaaBadge(
                        piece: p,
                        theme: pieceTheme,
                        frozen: frozen,
                      ),
                    if (isStep)
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF14551E).withValues(alpha: 0.55),
                        ),
                      ),
                    if (isPush)
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.orangeAccent, width: 3),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ArimaaBadge extends StatelessWidget {
  const _ArimaaBadge({
    required this.piece,
    required this.theme,
    required this.frozen,
  });

  final ArimaaPiece piece;
  final String theme;
  final bool frozen;

  @override
  Widget build(BuildContext context) {
    final isGold = piece.color == 'g';
    final bg = isGold
        ? (theme == 'wooden' ? const Color(0xFFD9A452) : const Color(0xFFF3C669))
        : (theme == 'wooden' ? const Color(0xFF7D7B75) : const Color(0xFFD6DAE0));
    final border = isGold ? const Color(0xFF8A560B) : const Color(0xFF474E57);
    final label = switch (piece.type) {
      'E' => 'E',
      'M' => 'M',
      'H' => 'H',
      'D' => 'D',
      'C' => 'C',
      _ => 'R',
    };
    return FractionallySizedBox(
      widthFactor: 0.84,
      heightFactor: 0.84,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(theme == 'minimal' ? 6 : 10),
              border: Border.all(
                color: frozen ? Colors.lightBlueAccent : border,
                width: frozen ? 2.6 : (theme == 'bold' ? 2.8 : 1.8),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: isGold
                        ? const Color(0xFF4A2E04)
                        : const Color(0xFF20262E),
                  ),
                ),
                Text(
                  '${piece.strength}',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: isGold
                        ? const Color(0xFF6B4207)
                        : const Color(0xFF4A5461),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
