import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/go/go_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

int _computeGoMove(Map<String, Object?> args) {
  final state = GoState(
    size: args['size'] as int,
    board: (args['board'] as List).cast<String?>(),
    turn: args['turn'] as String,
    koPoint: args['koPoint'] as int?,
    consecutivePasses: args['passes'] as int,
    blackCaptures: args['bCap'] as int,
    whiteCaptures: args['wCap'] as int,
  );
  return GoEngine.chooseAiMove(state, args['level'] as int);
}

class GoScreen extends ConsumerStatefulWidget {
  const GoScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<GoScreen> createState() => _GoScreenState();
}

class _GoScreenState extends ConsumerState<GoScreen> {
  late GoState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late String _variant;
  late String _timeControl;
  late GameClockController _clock;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  int? _viewPly;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('go')!;
  String get _aiColor => _humanColor == 'b' ? 'w' : 'b';
  int get _size => _variant == '13x13' ? 13 : 9;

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
    final prefs = store.preferences['go'] ?? const {};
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
    _variant = (widget.config.variant ?? prefs['variant']?.toString()) == '13x13'
        ? '13x13'
        : '9x9';
    _timeControl =
        widget.config.timeControl ?? prefs['timeControl']?.toString() ?? 'off';
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    _state = GoState(size: _size);
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw('go', widget.config.replayId!);
      final v = entry?['variant']?.toString();
      if (v == '13x13') _variant = '13x13';
      _state = GoState(size: _size);
      final moves = entry?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final tok = m.toString();
          if (tok == 'pass') {
            GoEngine.pass(_state, allowScoring: false);
          } else {
            final idx = GoEngine.parseCoord(tok, _size);
            if (idx != null) GoEngine.playStone(_state, idx);
          }
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('go');
      if (active?['variant'] == '13x13') _variant = '13x13';
      _state = GoState(size: _size);
      final moves = active?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final tok = m.toString();
          if (tok == 'pass') {
            GoEngine.pass(_state, allowScoring: false);
          } else {
            final idx = GoEngine.parseCoord(tok, _size);
            if (idx != null) GoEngine.playStone(_state, idx);
          }
        }
      }
      _clock.restore(active?['clocks'] as Map<String, dynamic>?);
    }

    if (!_recorded && !_state.isOver && !_state.scoring) {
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
    _state.finished = true;
    _state.winner = loser == 'b' ? 'w' : 'b';
    _finish(reason: 'timeout');
  }

  void _newGame() {
    _gen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    setState(() {
      _state = GoState(size: _size);
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('go');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _tapPoint(int idx) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_state.scoring) {
      GoEngine.toggleDeadGroup(_state, idx);
      AppHaptics.selection(ref);
      setState(() {});
      return;
    }
    if (_mode == 'ai' && _state.turn != _humanColor) return;
    final prevCap = _state.blackCaptures + _state.whiteCaptures;
    if (!GoEngine.playStone(_state, idx)) return;
    final newCap = _state.blackCaptures + _state.whiteCaptures;
    AppHaptics.light(ref);
    ref.playGameSound(
      newCap > prevCap ? GameSoundType.capture : GameSoundType.move,
    );
    setState(() {});
    _persist();
    _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _pass() {
    if (_viewPly != null || _aiThinking || _state.isOver || _state.scoring) {
      return;
    }
    if (_mode == 'ai' && _state.turn != _humanColor) return;
    GoEngine.pass(_state);
    AppHaptics.selection(ref);
    ref.playGameSound(GameSoundType.tap);
    setState(() {});
    _persist();
    if (_state.scoring) {
      _clock.stop();
    } else if (_mode == 'ai' && _state.turn == _aiColor) {
      _runAi();
    }
  }

  Future<void> _runAi() async {
    final g = ++_gen;
    setState(() => _aiThinking = true);
    final idx = await compute(_computeGoMove, {
      'size': _state.size,
      'board': List<String?>.from(_state.board),
      'turn': _state.turn,
      'koPoint': _state.koPoint,
      'passes': _state.consecutivePasses,
      'bCap': _state.blackCaptures,
      'wCap': _state.whiteCaptures,
      'level': _level,
    });
    if (!mounted || g != _gen || _state.isOver || _state.scoring) return;
    setState(() => _aiThinking = false);
    if (idx < 0) {
      GoEngine.pass(_state);
      ref.playGameSound(GameSoundType.tap);
    } else {
      final prevCap = _state.blackCaptures + _state.whiteCaptures;
      GoEngine.playStone(_state, idx);
      final newCap = _state.blackCaptures + _state.whiteCaptures;
      ref.playGameSound(
        newCap > prevCap ? GameSoundType.capture : GameSoundType.move,
      );
    }
    setState(() {});
    _persist();
    if (_state.scoring) {
      _clock.stop();
    } else {
      _clock.startTurn(_state.turn, grantIncrementToPrevious: true);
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
      'go',
      _state.isOver || _state.history.isEmpty
          ? null
          : {
              'mode': _mode,
              'variant': _variant,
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

  Future<void> _finish({String reason = 'score'}) async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('go');

    final String outcome;
    final String title;
    final String subtitle;
    if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = _state.resultSummary ??
          (reason == 'resignation'
              ? (won ? 'Opponent resigned' : 'You resigned')
              : (reason == 'timeout'
                  ? (won ? 'Opponent ran out of time' : 'You ran out of time')
                  : 'Game complete'));
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'b' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'b' ? 'Black' : 'White'} Wins!';
      subtitle = _state.resultSummary ?? reason;
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'go',
      mode: _mode,
      variant: _variant,
      difficulty: '$_level',
      humanSide: _humanColor,
      winnerSide: _state.winner,
      outcomeForUser: outcome,
      endReason: reason,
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
      onExport: () => ShareService.copyText(
        context,
        GoEngine.toSgf(_state),
        message: 'SGF copied to clipboard',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('go');
    final pieceTheme = ref.watch(appSettingsProvider).pieceThemeFor('go');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final topColor = _humanColor == 'b' ? 'w' : 'b';
    final scorePreview = _state.scoring ? GoEngine.score(_state) : null;
    final lastMove = display.history.reversed.firstWhere(
      (m) => m != 'pass',
      orElse: () => '',
    );
    final lastIdx =
        lastMove.isNotEmpty ? GoEngine.parseCoord(lastMove, display.size) : null;

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.scoring
            ? 'Tap dead groups • B ${scorePreview!.blackTotal.toStringAsFixed(1)} – W ${scorePreview.whiteTotal.toStringAsFixed(1)}'
            : _state.isOver
                ? (_state.resultSummary ?? '${_state.winner == 'b' ? 'Black' : 'White'} wins')
                : _aiThinking
                    ? 'Go AI Level $_level thinking…'
                    : '${_state.turn == 'b' ? 'Black' : 'White'} to play';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? '$_variant • MCTS L$_level • Dart'
          : '$_variant • Pass & Play',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai'
            ? 'Go AI (L$_level)'
            : (topColor == 'b' ? 'Black' : 'White'),
        swatchColor:
            topColor == 'b' ? const Color(0xFF1A1A1A) : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' ? stats.engineRatings['$_level']?.rating : null,
        ratingRd: _mode == 'ai' ? stats.engineRatings['$_level']?.rd : null,
        scoreBadge:
            'Cap: ${topColor == 'b' ? display.blackCaptures : display.whiteCaptures}',
        isActive: !_state.isOver &&
            !_state.scoring &&
            display.turn == topColor &&
            _viewPly == null,
        isThinking: _aiThinking,
        clockMs: _clock.msFor(topColor),
        clockEnabled: _clock.isEnabled,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai'
            ? 'You (${_humanColor == 'b' ? 'Black' : 'White'})'
            : (_humanColor == 'b' ? 'Black' : 'White'),
        swatchColor: _humanColor == 'b'
            ? const Color(0xFF1A1A1A)
            : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' ? stats.rating.rating : null,
        ratingRd: _mode == 'ai' ? stats.rating.rd : null,
        scoreBadge:
            'Cap: ${_humanColor == 'b' ? display.blackCaptures : display.whiteCaptures}',
        isActive: !_state.isOver &&
            !_state.scoring &&
            display.turn == _humanColor &&
            _viewPly == null,
        clockMs: _clock.msFor(_humanColor),
        clockEnabled: _clock.isEnabled,
      ),
      extraBoardBottom: _viewPly == null && !_state.isOver
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: _state.scoring
                  ? Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              GoEngine.finalizeScore(_state);
                              setState(() {});
                              _finish(reason: 'score');
                            },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Accept Score'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _state.scoring = false;
                            _state.consecutivePasses = 0;
                            _state.deadPoints.clear();
                          }),
                          child: const Text('Resume'),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _aiThinking ? null : _pass,
                          icon: const Icon(Icons.skip_next_rounded, size: 18),
                          label: const Text('Pass'),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Komi ${_state.komi}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
            )
          : null,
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
        _state.finished = true;
        _state.winner = _aiColor;
        _finish(reason: 'resignation');
      },
      canResign: !_state.isOver && _state.history.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      menuItems: [
        GameMenuItem(
          icon: Icons.copy_rounded,
          title: 'Copy SGF',
          onTap: () => ShareService.copyText(
            context,
            GoEngine.toSgf(_state),
            message: 'SGF copied to clipboard',
          ),
        ),
      ],
      statusText: statusText,
      statusHighlight: _state.isOver || _state.scoring || _viewPly != null,
      board: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final dim = constraints.biggest.shortestSide;
              final cell = dim / display.size;
              return GestureDetector(
                onTapUp: (d) {
                  final c = (d.localPosition.dx / cell).floor();
                  final r = (d.localPosition.dy / cell).floor();
                  if (r >= 0 && r < display.size && c >= 0 && c < display.size) {
                    _tapPoint(r * display.size + c);
                  }
                },
                child: CustomPaint(
                  size: Size(dim, dim),
                  painter: _GoBoardPainter(
                    state: display,
                    lastIdx: lastIdx,
                    pieceTheme: pieceTheme,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GoBoardPainter extends CustomPainter {
  const _GoBoardPainter({
    required this.state,
    required this.lastIdx,
    required this.pieceTheme,
  });

  final GoState state;
  final int? lastIdx;
  final String pieceTheme;

  @override
  void paint(Canvas canvas, Size size) {
    final n = state.size;
    final cell = size.width / n;
    final half = cell / 2;

    final bgPaint = Paint()..color = const Color(0xFFDAB466);
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(rrect, bgPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF4D3511)
      ..strokeWidth = 1.0;

    for (var i = 0; i < n; i++) {
      final p = half + i * cell;
      canvas.drawLine(Offset(half, p), Offset(size.width - half, p), linePaint);
      canvas.drawLine(Offset(p, half), Offset(p, size.height - half), linePaint);
    }

    // Star points
    final stars = n == 9 ? [2, 4, 6] : [3, 6, 9];
    final starPaint = Paint()..color = const Color(0xFF3E290A);
    for (final sr in stars) {
      for (final sc in stars) {
        canvas.drawCircle(
          Offset(half + sc * cell, half + sr * cell),
          n == 9 ? 3.2 : 2.6,
          starPaint,
        );
      }
    }

    // Stones
    final r = cell * 0.45;
    for (var i = 0; i < state.board.length; i++) {
      final s = state.board[i];
      if (s == null) continue;
      final row = i ~/ n;
      final col = i % n;
      final center = Offset(half + col * cell, half + row * cell);
      final isBlack = s == 'b';
      final isDead = state.deadPoints.contains(i);

      final alpha = isDead ? 0.42 : 1.0;
      if (pieceTheme != 'flat') {
        canvas.drawCircle(
          center + const Offset(1.1, 1.5),
          r,
          Paint()..color = Colors.black.withValues(alpha: 0.28 * alpha),
        );
      }

      final baseFill = switch (pieceTheme) {
        'jade' => isBlack ? const Color(0xFF144530) : const Color(0xFFDDEFE3),
        'contrast' => isBlack ? const Color(0xFF0A0F1F) : const Color(0xFFFFFBEB),
        'flat' => isBlack ? const Color(0xFF222428) : const Color(0xFFF3F2EE),
        _ => isBlack ? const Color(0xFF171717) : const Color(0xFFF6F4EE),
      };

      final stonePaint = Paint();
      if (pieceTheme == 'classic' || pieceTheme == 'jade') {
        final highlight = isBlack
            ? (pieceTheme == 'jade'
                ? const Color(0xFF2E7D5B)
                : const Color(0xFF555555))
            : Colors.white;
        stonePaint.shader = RadialGradient(
          center: const Alignment(-0.32, -0.34),
          radius: 0.85,
          colors: [
            highlight.withValues(alpha: alpha),
            baseFill.withValues(alpha: alpha),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      } else {
        stonePaint.color = baseFill.withValues(alpha: alpha);
      }
      canvas.drawCircle(center, r, stonePaint);

      final rimColor = switch (pieceTheme) {
        'contrast' =>
          isBlack ? const Color(0xFF38BDF8) : const Color(0xFFB45309),
        'jade' => isBlack ? const Color(0xFF0B291C) : const Color(0xFF6B9E7B),
        _ => isBlack ? Colors.black : const Color(0xFF8C8880),
      };
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = rimColor.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = pieceTheme == 'contrast' ? 2.2 : 0.9,
      );

      if (pieceTheme == 'letter') {
        final tp = TextPainter(
          text: TextSpan(
            text: isBlack ? 'B' : 'W',
            style: TextStyle(
              fontSize: r * 1.15,
              fontWeight: FontWeight.w900,
              color: (isBlack ? Colors.white : Colors.black)
                  .withValues(alpha: alpha),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          center - Offset(tp.width / 2, tp.height / 2),
        );
      }

      if (lastIdx == i) {
        final markerColor = pieceTheme == 'contrast'
            ? (isBlack ? const Color(0xFF38BDF8) : const Color(0xFFB45309))
            : (isBlack ? Colors.white : Colors.black);
        canvas.drawCircle(
          center,
          pieceTheme == 'letter' ? r * 0.78 : r * 0.34,
          Paint()
            ..color = markerColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GoBoardPainter old) => true;
}
