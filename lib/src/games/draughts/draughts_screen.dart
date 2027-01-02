import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/draughts/draughts_engine.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/service/sound_service.dart';
import 'package:vaibhav_games/src/service/wasm_ai_service.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_result_sheet.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_screen_scaffold.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

const Map<int, ({int depth, double time})> _scanLevels = {
  1: (depth: 1, time: 0.05),
  2: (depth: 2, time: 0.08),
  3: (depth: 4, time: 0.14),
  4: (depth: 6, time: 0.22),
  5: (depth: 8, time: 0.35),
  6: (depth: 10, time: 0.55),
  7: (depth: 13, time: 0.90),
  8: (depth: 0, time: 1.40),
};

String? _computeFallbackDraughts(Map<String, Object?> args) {
  final hist = (args['history'] as List).cast<String>();
  final g = DraughtsState();
  for (final tok in hist) {
    final m = DraughtsEngine.parsePdnToken(g, tok);
    if (m != null) DraughtsEngine.applyMove(g, m);
  }
  return DraughtsEngine.chooseFallbackMove(g, args['level'] as int)?.toPdn();
}

class DraughtsScreen extends ConsumerStatefulWidget {
  const DraughtsScreen({
    super.key,
    required this.config,
    required this.onSwitchGame,
  });

  final GameLaunchConfig config;
  final ValueChanged<String> onSwitchGame;

  @override
  ConsumerState<DraughtsScreen> createState() => _DraughtsScreenState();
}

class _DraughtsScreenState extends ConsumerState<DraughtsScreen> {
  late DraughtsState _state;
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
  List<DraughtsMove> _legalMoves = const [];
  int? _viewPly;
  int _gen = 0;

  GameMeta get _meta => findGameMeta('draughts')!;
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
    final prefs = store.preferences['draughts'] ?? const {};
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
    _state = DraughtsState();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    _recorded = false;
    _viewPly = null;

    if (widget.config.replayId != null) {
      final entry =
          store.findHistoryEntryRaw('draughts', widget.config.replayId!);
      final moves = entry?['moves'];
      if (moves is List) {
        for (final tok in moves) {
          final m = DraughtsEngine.parsePdnToken(_state, tok.toString());
          if (m != null) DraughtsEngine.applyMove(_state, m);
        }
        _recorded = true;
        _viewPly = 0;
      }
    } else if (widget.config.resume) {
      final active = store.activeGameRaw('draughts');
      final moves = active?['moves'];
      if (moves is List) {
        for (final tok in moves) {
          final m = DraughtsEngine.parsePdnToken(_state, tok.toString());
          if (m != null) DraughtsEngine.applyMove(_state, m);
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
    _legalMoves = DraughtsEngine.legalMoves(_state);
  }

  void _onFlag(String loser) {
    if (_recorded || _state.isOver) return;
    _state.winner = loser == 'w' ? 'b' : 'w';
    _finish(reason: 'timeout');
  }

  void _newGame() {
    _gen++;
    _clock.configure(timeControl: _timeControl, side1Key: 'w', side2Key: 'b');
    setState(() {
      _state = DraughtsState();
      _selectedSq = null;
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      _recorded = false;
      _aiThinking = false;
      _viewPly = null;
      _refreshLegal();
    });
    ref.read(arcadeStoreProvider.notifier).clearActiveGame('draughts');
    ref.playGameSound(GameSoundType.start);
    if (_mode == 'ai' && _state.turn == _aiColor) _runAi();
  }

  void _tapSquare(int sq) {
    if (_viewPly != null || _aiThinking || _state.isOver) return;
    if (_mode == 'ai' && _state.turn != _humanColor) return;

    if (_selectedSq != null) {
      final matching = _legalMoves
          .where((m) => m.from == _selectedSq && m.to == sq)
          .toList();
      if (matching.isNotEmpty) {
        final m = matching.first;
        DraughtsEngine.applyMove(_state, m);
        AppHaptics.light(ref);
        ref.playGameSound(
          m.captures.isNotEmpty
              ? GameSoundType.capture
              : (m.promotes ? GameSoundType.promote : GameSoundType.move),
        );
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
        return;
      }
    }

    if (_legalMoves.any((m) => m.from == sq)) {
      AppHaptics.selection(ref);
      setState(() => _selectedSq = sq);
    } else {
      setState(() => _selectedSq = null);
    }
  }

  Future<void> _runAi() async {
    final g = ++_gen;
    setState(() => _aiThinking = true);
    final cfg = _scanLevels[_level] ?? _scanLevels[4]!;
    final hubPos = DraughtsEngine.toScanHubPos(_state);
    DraughtsMove? chosen;

    final scanStr = await ref.read(wasmAiServiceProvider).draughtsSearch(
          hubPos: hubPos,
          depth: cfg.depth,
          time: cfg.time,
        );
    if (scanStr != null) {
      chosen = DraughtsEngine.parseScanHubMove(_state, scanStr);
    }
    if (chosen == null) {
      final fallbackStr = await compute(_computeFallbackDraughts, {
        'history': List<String>.from(_state.history),
        'level': _level,
      });
      if (fallbackStr != null) {
        chosen = DraughtsEngine.parsePdnToken(_state, fallbackStr);
      }
    }

    if (!mounted || g != _gen || _state.isOver) return;
    setState(() => _aiThinking = false);
    if (chosen != null) {
      DraughtsEngine.applyMove(_state, chosen);
      ref.playGameSound(
        chosen.captures.isNotEmpty ? GameSoundType.capture : GameSoundType.move,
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
    if (_viewPly != null || _state.history.isEmpty || _recorded) return;
    _gen++;
    final target = (_state.history.length - (_mode == 'ai' ? 2 : 1))
        .clamp(0, _state.history.length);
    setState(() {
      _state = _state.stateAtPly(target);
      _selectedSq = null;
      _aiThinking = false;
      _refreshLegal();
    });
    _persist();
  }

  void _persist() {
    if (_recorded) return;
    ref.read(arcadeStoreProvider.notifier).saveActiveGame(
      'draughts',
      _state.isOver || _state.history.isEmpty
          ? null
          : {
              'mode': _mode,
              'variant': 'international',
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

  Future<void> _finish({String reason = 'finished'}) async {
    if (_recorded) return;
    _recorded = true;
    _clock.stop();
    final notifier = ref.read(arcadeStoreProvider.notifier);
    await notifier.clearActiveGame('draughts');

    final String outcome;
    final String title;
    final String subtitle;
    if (_mode == 'ai') {
      final won = _state.winner == _humanColor;
      outcome = won ? 'win' : 'loss';
      title = won ? 'Victory!' : 'Defeat';
      subtitle = reason == 'timeout'
          ? (won ? 'Opponent ran out of time' : 'You ran out of time')
          : (won
              ? 'You beat Scan 3.1 (L$_level)'
              : 'Scan 3.1 (L$_level) wins');
      ref.playGameSound(won ? GameSoundType.win : GameSoundType.loss);
    } else {
      outcome = _state.winner == 'w' ? 'p1_win' : 'p2_win';
      title = '${_state.winner == 'w' ? 'White' : 'Black'} Wins!';
      subtitle = reason;
      ref.playGameSound(GameSoundType.win);
    }

    final rc = await notifier.recordCompletedGame(
      'draughts',
      mode: _mode,
      variant: 'international',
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
        DraughtsEngine.toPdn(_state),
        message: 'PDN copied to clipboard',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final boardTheme = settings.boardTheme;
    final pieceTheme = settings.pieceThemeFor('draughts');
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor('draughts');
    final display = _viewPly != null ? _state.stateAtPly(_viewPly!) : _state;
    final cnt = DraughtsEngine.counts(display);
    final targets = _viewPly == null && _selectedSq != null
        ? _legalMoves
            .where((m) => m.from == _selectedSq)
            .map((m) => m.to)
            .toSet()
        : <int>{};
    final topColor = _flipped ? 'w' : 'b';
    final botColor = _flipped ? 'b' : 'w';
    final mustCapture = _legalMoves.isNotEmpty && _legalMoves.first.captures.isNotEmpty;

    final statusText = _viewPly != null
        ? 'Reviewing move $_viewPly of ${_state.history.length}'
        : _state.isOver
            ? '${_state.winner == 'w' ? 'White' : 'Black'} wins!'
            : _aiThinking
                ? 'Scan 3.1 (L$_level) thinking…'
                : mustCapture
                    ? '${display.turn == 'w' ? 'White' : 'Black'} must capture (${_legalMoves.first.captures.length})!'
                    : '${display.turn == 'w' ? 'White' : 'Black'} to move';

    return GameScreenScaffold(
      game: _meta,
      engineStatusLabel: _mode == 'ai'
          ? 'Scan 3.1 • 10×10 • L$_level • WASM'
          : '10×10 • Pass & Play',
      topPlayer: PlayerBarInfo(
        name: _mode == 'ai' && topColor == _aiColor
            ? 'Scan 3.1 (L$_level)'
            : (topColor == 'w' ? 'White' : 'Black'),
        swatchColor:
            topColor == 'w' ? const Color(0xFFF5F3F0) : const Color(0xFF1A1A1A),
        rating: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rating
            : (_mode == 'ai' ? stats.rating.rating : null),
        ratingRd: _mode == 'ai' && topColor == _aiColor
            ? stats.engineRatings['$_level']?.rd
            : (_mode == 'ai' ? stats.rating.rd : null),
        scoreBadge: '${topColor == 'w' ? cnt.white : cnt.black}',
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
        scoreBadge: '${botColor == 'w' ? cnt.white : cnt.black}',
        isActive: !_state.isOver && display.turn == botColor && _viewPly == null,
        clockMs: _clock.msFor(botColor),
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
      onFlip: () => setState(() => _flipped = !_flipped),
      onResign: () {
        _state.winner = _aiColor;
        _finish(reason: 'resignation');
      },
      canResign: !_state.isOver && _state.history.isNotEmpty,
      onNewGame: _newGame,
      onSwitchGame: widget.onSwitchGame,
      menuItems: [
        GameMenuItem(
          icon: Icons.copy_rounded,
          title: 'Copy PDN',
          onTap: () => ShareService.copyText(
            context,
            DraughtsEngine.toPdn(_state),
            message: 'PDN copied to clipboard',
          ),
        ),
      ],
      statusText: statusText,
      statusHighlight: mustCapture || _state.isOver || _viewPly != null,
      board: AspectRatio(
        aspectRatio: 1,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 10,
          ),
          itemCount: 100,
          itemBuilder: (ctx, visIdx) {
            final sq = _flipped ? 99 - visIdx : visIdx;
            final r = sq ~/ 10;
            final c = sq % 10;
            final isLight = (r + c) % 2 == 0;
            final p = display.board[sq];
            final isSel = _selectedSq == sq;
            final isTarget = targets.contains(sq);
            return GestureDetector(
              onTap: () => _tapSquare(sq),
              child: Container(
                color: isSel
                    ? const Color(0xFF7B9F35)
                    : (isLight ? boardTheme.light : boardTheme.dark),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (p != null)
                      _DraughtsDisc(piece: p, theme: pieceTheme),
                    if (isTarget)
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF14551E).withValues(alpha: 0.55),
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

class _DraughtsDisc extends StatelessWidget {
  const _DraughtsDisc({required this.piece, required this.theme});

  final DraughtsPiece piece;
  final String theme;

  static final Map<String, String> _svgCache = {};

  static String _buildSvg(bool isWhite, bool isKing, String theme) {
    switch (theme) {
      case 'letter':
        final bg = isWhite ? '#f8f4ea' : '#1c1f24';
        final fg = isWhite ? '#1c1917' : '#f8f4ea';
        final rim = isWhite ? '#475569' : '#94a3b8';
        final letter = isKing ? 'K' : 'M';
        final badgeColor = isKing ? '#f59e0b' : rim;
        return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
            '<circle cx="22.5" cy="23.5" r="17" fill="rgba(0,0,0,0.35)"/>'
            '<circle cx="22.5" cy="22.5" r="17" fill="$bg" stroke="$badgeColor" stroke-width="2.6"/>'
            '<text x="22.5" y="29.5" text-anchor="middle" font-family="sans-serif" font-size="21" font-weight="800" fill="$fg">$letter</text>'
            '</svg>';
      case 'flat':
        final fill = isWhite ? '#f5f3ee' : '#222428';
        final rim = isWhite ? '#5a5650' : '#8b8f96';
        final crown = isKing
            ? '<path d="M14 27.5h17l1.8-9.2-5.2 3.8L22.5 14l-5.1 8.1-5.2-3.8L14 27.5z" fill="#eab308"/>'
            : '<circle cx="22.5" cy="22.5" r="8" fill="none" stroke="$rim" stroke-width="1.6" opacity="0.5"/>';
        return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
            '<circle cx="22.5" cy="22.5" r="17" fill="$fill" stroke="$rim" stroke-width="2"/>$crown</svg>';
      case 'wood':
        final outer = isWhite ? '#e8cfa0' : '#4a2c18';
        final mid = isWhite ? '#d6b479' : '#3a2110';
        final rim = isWhite ? '#8a6232' : '#9c7246';
        final groove = isWhite ? '#b58b52' : '#221208';
        final crown = isKing
            ? '<path d="M13 28.5h19l2-10-5.8 4.2L22.5 14l-5.7 8.7L11 18.5l2 10z" fill="#fbbf24" stroke="#78350f" stroke-width="1.4" stroke-linejoin="round"/>'
            : '';
        return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
            '<circle cx="22.5" cy="23.5" r="17" fill="rgba(0,0,0,0.4)"/>'
            '<circle cx="22.5" cy="22.5" r="17" fill="$outer" stroke="$rim" stroke-width="1.8"/>'
            '<circle cx="22.5" cy="22.5" r="13" fill="$mid" stroke="$groove" stroke-width="1.4"/>'
            '<circle cx="22.5" cy="22.5" r="8.8" fill="$outer" stroke="$groove" stroke-width="1.1"/>$crown</svg>';
      case 'contrast':
        final outer = isWhite ? '#fef3c7' : '#0f172a';
        final rim = isWhite ? '#b45309' : '#38bdf8';
        final inner = isWhite ? '#f59e0b' : '#0284c7';
        final crown = isKing
            ? '<polygon points="22.5,11 26,19 34,19 27.5,24 30,32 22.5,27 15,32 17.5,24 11,19 19,19" fill="${isWhite ? '#78350f' : '#fde047'}"/>'
            : '<circle cx="22.5" cy="22.5" r="6.5" fill="none" stroke="$inner" stroke-width="2.4"/>';
        return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
            '<circle cx="22.5" cy="22.5" r="17" fill="$outer" stroke="$rim" stroke-width="3.2"/>$crown</svg>';
      default: // classic
        final outer = isWhite ? '#f8fafc' : '#1e293b';
        final mid = isWhite ? '#e2e8f0' : '#334155';
        final rim = isWhite ? '#64748b' : '#94a3b8';
        final groove = isWhite ? '#cbd5e1' : '#0f172a';
        final crown = isKing
            ? '<path d="M13 28.5h19l2-10-5.8 4.2L22.5 14l-5.7 8.7L11 18.5l2 10z" fill="#fbbf24" stroke="#78350f" stroke-width="1.5" stroke-linejoin="round"/><rect x="13" y="29.5" width="19" height="2.6" rx="1.2" fill="#f59e0b" stroke="#78350f" stroke-width="1.2"/>'
            : '';
        return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
            '<circle cx="22.5" cy="23.5" r="17" fill="rgba(2,6,23,0.45)"/>'
            '<circle cx="22.5" cy="22.5" r="17" fill="$outer" stroke="$rim" stroke-width="1.8"/>'
            '<circle cx="22.5" cy="22.5" r="13.2" fill="$mid" stroke="$groove" stroke-width="1.4"/>'
            '<circle cx="22.5" cy="22.5" r="9.4" fill="$outer" stroke="$groove" stroke-width="1.2"/>$crown</svg>';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isW = piece.color == 'w';
    final key = '$theme:$isW:${piece.king}';
    final svg = _svgCache.putIfAbsent(key, () => _buildSvg(isW, piece.king, theme));
    return FractionallySizedBox(
      widthFactor: 0.92,
      heightFactor: 0.92,
      child: SvgPicture.string(svg, fit: BoxFit.contain),
    );
  }
}
