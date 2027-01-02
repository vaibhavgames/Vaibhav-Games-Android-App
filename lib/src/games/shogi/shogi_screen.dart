import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/shogi/shogi_engine.dart';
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

String? _computeShogiUsi(Map<String, Object?> args) {
  final hist = (args['history'] as List).cast<String>();
  final state = ShogiState();
  for (final u in hist) {
    final m = ShogiEngine.parseUsi(u);
    if (m != null) ShogiEngine.applyMove(state, m);
  }
  return ShogiEngine.chooseAiMove(state, args['level'] as int)?.toUsi();
}

const Map<String, String> _kanji = {
  'K': '玉', 'R': '飛', 'B': '角', 'G': '金', 'S': '銀', 'N': '桂', 'L': '香', 'P': '歩',
  '+R': '龍', '+B': '馬', '+S': '全', '+N': '圭', '+L': '杏', '+P': 'と',
};

const Map<String, String> _kanji2 = {
  'K': '王將', 'R': '飛車', 'B': '角行', 'G': '金將', 'S': '銀將', 'N': '桂馬', 'L': '香車', 'P': '步兵',
  '+R': '龍王', '+B': '龍馬', '+S': '成銀', '+N': '成桂', '+L': '成香', '+P': 'と金',
};

const Map<String, String> _eng = {
  'K': 'K', 'R': 'R', 'B': 'B', 'G': 'G', 'S': 'S', 'N': 'N', 'L': 'L', 'P': 'P',
  '+R': '+R', '+B': '+B', '+S': '+S', '+N': '+N', '+L': '+L', '+P': '+P',
};

class ShogiScreen extends ConsumerStatefulWidget {
  const ShogiScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<ShogiScreen> createState() => _ShogiScreenState();
}

class _ShogiScreenState extends ConsumerState<ShogiScreen> {
  late ShogiState _state;
  late String _mode;
  late int _level;
  late String _humanColor;
  late String _timeControl;
  late GameClockController _clock;
  late int _startedAt;
  bool _recorded = false;
  bool _aiThinking = false;
  bool _flipped = false;
  int? _selectedSq;
  String? _selectedDrop;
  List<ShogiMove> _legalCache = const [];
  int? _viewPly;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('shogi')!;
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
    final prefs = store.preferences['shogi'] ?? const {};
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
    _flipped = _humanColor == 'w';
    _timeControl =
        widget.config.timeControl ?? prefs['timeControl']?.toString() ?? 'off';
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    _state = ShogiState();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry = store.findHistoryEntryRaw('shogi', widget.config.replayId!);
      final moves = entry?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final parsed = ShogiEngine.parseUsi(m.toString());
          if (parsed != null) ShogiEngine.applyMove(_state, parsed);
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('shogi');
      final moves = active?['moves'];
      if (moves is List) {
        for (final m in moves) {
          final parsed = ShogiEngine.parseUsi(m.toString());
          if (parsed != null) ShogiEngine.applyMove(_state, parsed);
        }
      }
      _clock.restore(active?['clocks'] as Map<String, dynamic>?);
    }

    _refreshLegal();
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

  void _refreshLegal() {
    _legalCache = ShogiEngine.legalMoves(_state);
  }

  void _onFlag(String loser) {
    if (_recorded || _state.isOver) return;
    _state.winner = loser == 'b' ? 'w' : 'b';
    _state.endReason = 'timeout';
    _finish();
  }

  void _newGame() {
    _gen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'b', side2Key: 'w');
    setState(() {
      _state = ShogiState();
      _selectedSq = null;
      _selectedDrop = null;
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
      _refreshLegal();
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('shogi');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  Future<void> _tapSquare(int sq) async {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;

    if (_selectedDrop != null) {
      final matching = _legalCache.where(
        (m) => m.isDrop && m.dropType == _selectedDrop && m.to == sq,
      );
      if (matching.isNotEmpty) {
        _commitMove(matching.first);
        return;
      }
      setState(() => _selectedDrop = null);
    }

    if (_selectedSq != null) {
      final options = _legalCache
          .where((m) => !m.isDrop && m.from == _selectedSq && m.to == sq)
          .toList();
      if (options.isNotEmpty) {
        ShogiMove chosen = options.first;
        if (options.length > 1) {
          final prom = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Promote piece?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('No'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Promote'),
                ),
              ],
            ),
          );
          if (prom == null) return;
          chosen = options.firstWhere((m) => m.promote == prom);
        }
        _commitMove(chosen);
        return;
      }
    }

    final p = _state.board[sq];
    if (p != null && p.color == _state.turn) {
      AppHaptics.selection(ref);
      setState(() {
        _selectedSq = sq;
        _selectedDrop = null;
      });
    } else {
      setState(() {
        _selectedSq = null;
        _selectedDrop = null;
      });
    }
  }

  void _commitMove(ShogiMove move) {
    final wasCapture = !move.isDrop && _state.board[move.to] != null;
    ShogiEngine.applyMove(_state, move);
    AppHaptics.light(ref);
    if (move.promote) {
      ref.playGameSound(GameSoundType.promote);
    } else if (wasCapture) {
      ref.playGameSound(GameSoundType.capture);
    } else if (ShogiEngine.isInCheck(_state.board, _state.turn)) {
      ref.playGameSound(GameSoundType.check);
    } else {
      ref.playGameSound(GameSoundType.move);
    }
    setState(() {
      _selectedSq = null;
      _selectedDrop = null;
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

  Future<void> _runAi() async {
    final g = ++_gen;
    setState(() => _aiThinking = true);
    final usi = await compute(_computeShogiUsi, {
      'history': List<String>.from(_state.history),
      'level': _level,
    });
    if (!mounted || g != _gen || _state.isOver) return;
    setState(() => _aiThinking = false);
    final move = usi != null ? ShogiEngine.parseUsi(usi) : null;
    if (move != null) {
      final wasCapture = !move.isDrop && _state.board[move.to] != null;
      ShogiEngine.applyMove(_state, move);
      ref.playGameSound(wasCapture ? GameSoundType.capture : GameSoundType.move);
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
    if (_viewPly != null || _state.history.isEmpty || _recorded) return;
    _gen++;
    final target = (_state.history.length - (_mode == 'ai' ? 2 : 1))
        .clamp(0, _state.history.length);
    setState(() {
      _state = _state.stateAtPly(target);
      _selectedSq = null;
      _selectedDrop = null;
      _aiThinking = false;
      _refreshLegal();
    });
    _persist();
  }

  void _persist() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'shogi',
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

  Future<void> _finish() async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('shogi');
    final reason = _state.endReason ?? 'checkmate';

    final String outcome;
    final String title;
    final String subtitle;
    if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = reason == 'timeout'
          ? (won ? 'Opponent ran out of time' : 'You ran out of time')
          : (won ? 'Checkmate against Shogi AI' : 'Checkmate by Shogi AI (L$_level)');
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'b' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'b' ? 'Sente' : 'Gote'} Wins!';
      subtitle = reason;
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'shogi',
      mode: _mode,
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
        ShogiEngine.toSfen(_state),
        message: 'SFEN copied to clipboard',
      ),
    );
  }

  Widget _handTray(String side, String pieceTheme) {
    final palette = context.palette;
    final hand = (_viewPly != null ? _state.stateAtPly(_viewPly!) : _state)
        .hands[side]!;
    final items = ShogiEngine.handOrder
        .where((t) => (hand[t] ?? 0) > 0)
        .toList();
    if (items.isEmpty) return const SizedBox(height: 6);
    final canSelect = _viewPly == null && !_state.isOver && _state.turn == side &&
        (_mode == 'pvp' || side == _humanColor);

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                backgroundColor: _selectedDrop == t && canSelect
                    ? palette.accent.withValues(alpha: 0.25)
                    : palette.surfaceElevated,
                label: Text(
                  '${_pieceLabel(ShogiPiece(color: side, type: t), pieceTheme)} ×${hand[t]}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.textStrong,
                  ),
                ),
                onPressed: canSelect
                    ? () {
                        AppHaptics.selection(ref);
                        setState(() {
                          _selectedDrop = _selectedDrop == t ? null : t;
                          _selectedSq = null;
                        });
                      }
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  String _pieceLabel(ShogiPiece p, String theme) {
    final key = p.promoted ? '+${p.type}' : p.type;
    return switch (theme) {
      'kanji' => _kanji[key] ?? p.type,
      'kanji2' => _kanji2[key] ?? p.type,
      _ => _eng[key] ?? p.type,
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('shogi');
    final pieceTheme = ref.watch(appSettingsProvider).pieceThemeFor('shogi');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final topColor = _flipped ? 'b' : 'w';
    final botColor = _flipped ? 'w' : 'b';
    final targets = _viewPly == null
        ? _legalCache
            .where((m) =>
                (_selectedDrop != null && m.isDrop && m.dropType == _selectedDrop) ||
                (_selectedSq != null && !m.isDrop && m.from == _selectedSq))
            .map((m) => m.to)
            .toSet()
        : <int>{};
    final inCheck = ShogiEngine.isInCheck(display.board, display.turn);

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.isOver
            ? '${_state.winner == 'b' ? 'Sente' : 'Gote'} wins!'
            : _aiThinking
                ? 'Shogi AI Level $_level thinking…'
                : inCheck
                    ? '${display.turn == 'b' ? 'Sente' : 'Gote'} is in check!'
                    : '${display.turn == 'b' ? 'Sente' : 'Gote'} to move';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Alpha-Beta • Level $_level • Dart'
          : 'Pass & Play • Dart',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' && topColor == _aiColor
            ? 'Shogi AI (L$_level)'
            : (topColor == 'b' ? 'Sente (Black)' : 'Gote (White)'),
        swatchColor:
            topColor == 'b' ? const Color(0xFF1A1A1A) : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rating
            : (_mode == 'ai' ? stats.rating.rating : null),
        ratingRd: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rd
            : (_mode == 'ai' ? stats.rating.rd : null),
        isActive: !_state.isOver && display.turn == topColor && _viewPly == null,
        isThinking: _aiThinking && topColor == _aiColor,
        clockMs: _clock.msFor(topColor),
        clockEnabled: _clock.isEnabled,
      ),
      bottomPlayer: PlayerBarInfo(
        name: _mode == 'ai' && botColor == _humanColor
            ? 'You (${botColor == 'b' ? 'Sente' : 'Gote'})'
            : (botColor == 'b' ? 'Sente (Black)' : 'Gote (White)'),
        swatchColor:
            botColor == 'b' ? const Color(0xFF1A1A1A) : const Color(0xFFF5F3F0),
        rating: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rating
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rating : null),
        ratingRd: _mode == 'ai' && botColor == _humanColor
            ? stats.rating.rd
            : (_mode == 'ai' ? stats.engineRatings['$_level']?.rd : null),
        isActive: !_state.isOver && display.turn == botColor && _viewPly == null,
        clockMs: _clock.msFor(botColor),
        clockEnabled: _clock.isEnabled,
      ),
      extraBoardTop: _handTray(topColor, pieceTheme),
      extraBoardBottom: _handTray(botColor, pieceTheme),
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
      onFlip: () => setState(() => _flipped = !_flipped),
      onResign: () {
        _state.winner = _aiColor;
        _state.endReason = 'resignation';
        _finish();
      },
      canResign: !_state.isOver && _state.history.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      menuItems: [
        GameMenuItem(
          icon: Icons.copy_rounded,
          title: 'Copy SFEN',
          onTap: () => ShareService.copyText(
            context,
            ShogiEngine.toSfen(_state),
            message: 'SFEN copied to clipboard',
          ),
        ),
      ],
      statusText: statusText,
      statusHighlight: inCheck || _state.isOver || _viewPly != null,
      board: AspectRatio(
        aspectRatio: 1,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: const Color(0xFF7D5825),
              borderRadius: BorderRadius.circular(8),
            ),
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 9,
                crossAxisSpacing: 1,
                mainAxisSpacing: 1,
              ),
              itemCount: 81,
              itemBuilder: (ctx, visIdx) {
                final sq = _flipped ? 80 - visIdx : visIdx;
                final p = display.board[sq];
                final selected = _selectedSq == sq;
                final isTarget = targets.contains(sq);
                return GestureDetector(
                  onTap: () => _tapSquare(sq),
                  child: Container(
                    color: selected
                        ? const Color(0xFFBCCF76)
                        : const Color(0xFFE6C27F),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (p != null)
                          Transform.rotate(
                            angle: (p.color == 'w') != _flipped ? math.pi : 0,
                            child: _ShogiTile(
                              label: _pieceLabel(p, pieceTheme),
                              promoted: p.promoted,
                            ),
                          ),
                        if (isTarget)
                          Container(
                            width: p == null ? 10 : 32,
                            height: p == null ? 10 : 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p == null
                                  ? Colors.black.withValues(alpha: 0.25)
                                  : Colors.transparent,
                              border: p != null
                                  ? Border.all(
                                      color: Colors.redAccent.withValues(alpha: 0.75),
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                          ),
                      ],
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

class _ShogiTile extends StatelessWidget {
  const _ShogiTile({required this.label, required this.promoted});

  final String label;
  final bool promoted;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ShogiPentagonPainter(),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: label.length > 1 ? 10.5 : 14.5,
              fontWeight: FontWeight.w800,
              color: promoted ? const Color(0xFFB71C1C) : const Color(0xFF1F170D),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShogiPentagonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.5, h * 0.08)
      ..lineTo(w * 0.84, h * 0.26)
      ..lineTo(w * 0.90, h * 0.92)
      ..lineTo(w * 0.10, h * 0.92)
      ..lineTo(w * 0.16, h * 0.26)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF6DFAB));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF7B5724)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
