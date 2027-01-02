import 'dart:math' as math;

class ArimaaPiece {
  const ArimaaPiece(this.color, this.type);
  final String color; // 'g' (Gold) | 's' (Silver)
  final String type; // R, C, D, H, M, E (Rabbit=1..Elephant=6)

  int get strength => switch (type) {
        'R' => 1,
        'C' => 2,
        'D' => 3,
        'H' => 4,
        'M' => 5,
        'E' => 6,
        _ => 0,
      };

  String get charCode => color == 'g' ? type.toUpperCase() : type.toLowerCase();

  static ArimaaPiece? fromChar(String ch) {
    final up = ch.toUpperCase();
    if (!'RCDHME'.contains(up)) return null;
    return ArimaaPiece(ch == up ? 'g' : 's', up);
  }
}

class ArimaaState {
  ArimaaState({
    List<ArimaaPiece?>? board,
    this.phase = 'play', // 'setup' | 'play'
    this.turn = 'g',
    this.stepsUsed = 0,
    this.turnNumber = 1,
    this.winner,
    this.endReason,
    List<String>? turnSteps,
    List<String>? history,
    this.turnStartBoard,
  })  : board = board ?? _defaultBoard(),
        turnSteps = turnSteps ?? <String>[],
        history = history ?? <String>[];

  static const Set<int> traps = {18, 21, 42, 45}; // c6, f6, c3, f3 (row 0 = rank 8)

  List<ArimaaPiece?> board;
  String phase;
  String turn;
  int stepsUsed;
  int turnNumber;
  String? winner;
  String? endReason;
  final List<String> turnSteps;
  final List<String> history;
  List<ArimaaPiece?>? turnStartBoard;

  bool get isOver => winner != null;
  int get stepsRemaining => 4 - stepsUsed;

  static List<ArimaaPiece?> _defaultBoard() {
    final b = List<ArimaaPiece?>.filled(64, null);
    // Silver back & front rows (ranks 8 & 7 -> rows 0 & 1)
    const sBack = ['R', 'R', 'R', 'R', 'R', 'R', 'R', 'R'];
    const sFront = ['C', 'D', 'H', 'M', 'E', 'H', 'D', 'C'];
    for (var c = 0; c < 8; c++) {
      b[c] = ArimaaPiece('s', sBack[c]);
      b[8 + c] = ArimaaPiece('s', sFront[c]);
      b[48 + c] = ArimaaPiece('g', sFront[7 - c]);
      b[56 + c] = ArimaaPiece('g', sBack[c]);
    }
    return b;
  }

  ArimaaState clone() => ArimaaState(
        board: List<ArimaaPiece?>.from(board),
        phase: phase,
        turn: turn,
        stepsUsed: stepsUsed,
        turnNumber: turnNumber,
        winner: winner,
        endReason: endReason,
        turnSteps: List<String>.from(turnSteps),
        history: List<String>.from(history),
        turnStartBoard:
            turnStartBoard == null ? null : List<ArimaaPiece?>.from(turnStartBoard!),
      );
}

abstract final class ArimaaEngine {
  static String sqName(int sq) =>
      '${String.fromCharCode(97 + sq % 8)}${8 - sq ~/ 8}';

  static int? parseSq(String s) {
    if (s.length < 2) return null;
    final c = s.codeUnitAt(0) - 97;
    final r = int.tryParse(s[1]);
    if (c < 0 || c >= 8 || r == null || r < 1 || r > 8) return null;
    return (8 - r) * 8 + c;
  }

  static List<int> neighbors(int sq) {
    final r = sq ~/ 8;
    final c = sq % 8;
    final out = <int>[];
    if (r > 0) out.add(sq - 8);
    if (r < 7) out.add(sq + 8);
    if (c > 0) out.add(sq - 1);
    if (c < 7) out.add(sq + 1);
    return out;
  }

  static bool isFrozen(List<ArimaaPiece?> board, int sq) {
    final p = board[sq];
    if (p == null) return false;
    var hasFriend = false;
    var hasStrongerEnemy = false;
    for (final n in neighbors(sq)) {
      final np = board[n];
      if (np == null) continue;
      if (np.color == p.color) {
        hasFriend = true;
      } else if (np.strength > p.strength) {
        hasStrongerEnemy = true;
      }
    }
    return hasStrongerEnemy && !hasFriend;
  }

  static List<int> stepTargets(ArimaaState g, int from) {
    if (g.isOver || g.stepsRemaining <= 0) return const [];
    final p = g.board[from];
    if (p == null || p.color != g.turn || isFrozen(g.board, from)) {
      return const [];
    }
    final fr = from ~/ 8;
    final out = <int>[];
    for (final n in neighbors(from)) {
      if (g.board[n] != null) continue;
      final tr = n ~/ 8;
      // Rabbits cannot step backward
      if (p.type == 'R') {
        if (p.color == 'g' && tr > fr) continue;
        if (p.color == 's' && tr < fr) continue;
      }
      out.add(n);
    }
    return out;
  }

  static List<int> pushableEnemies(ArimaaState g, int from) {
    if (g.isOver || g.stepsRemaining < 2) return const [];
    final p = g.board[from];
    if (p == null || p.color != g.turn || isFrozen(g.board, from)) {
      return const [];
    }
    final out = <int>[];
    for (final n in neighbors(from)) {
      final ep = g.board[n];
      if (ep != null && ep.color != p.color && p.strength > ep.strength) {
        final hasEmpty = neighbors(n).any((nn) => g.board[nn] == null);
        if (hasEmpty) out.add(n);
      }
    }
    return out;
  }

  static void _removeTrapped(List<ArimaaPiece?> board) {
    for (final trap in ArimaaState.traps) {
      final p = board[trap];
      if (p == null) continue;
      final supported = neighbors(trap).any((n) => board[n]?.color == p.color);
      if (!supported) board[trap] = null;
    }
  }

  static String _dirChar(int from, int to) {
    final diff = to - from;
    if (diff == -8) return 'n';
    if (diff == 8) return 's';
    if (diff == 1) return 'e';
    return 'w';
  }

  static bool applyStep(ArimaaState g, int from, int to) {
    if (!stepTargets(g, from).contains(to)) return false;
    g.turnStartBoard ??= List<ArimaaPiece?>.from(g.board);
    final p = g.board[from]!;
    g.board[to] = p;
    g.board[from] = null;
    g.turnSteps.add('${p.charCode}${sqName(from)}${_dirChar(from, to)}');
    g.stepsUsed += 1;
    _removeTrapped(g.board);
    if (g.stepsUsed >= 4) endTurn(g);
    return true;
  }

  static bool applyPush(ArimaaState g, int from, int enemySq, int enemyDest) {
    if (!pushableEnemies(g, from).contains(enemySq)) return false;
    if (!neighbors(enemySq).contains(enemyDest) || g.board[enemyDest] != null) {
      return false;
    }
    g.turnStartBoard ??= List<ArimaaPiece?>.from(g.board);
    final mover = g.board[from]!;
    final enemy = g.board[enemySq]!;
    g.board[enemyDest] = enemy;
    g.board[enemySq] = mover;
    g.board[from] = null;
    g.turnSteps.add(
      '${enemy.charCode}${sqName(enemySq)}${_dirChar(enemySq, enemyDest)} ${mover.charCode}${sqName(from)}${_dirChar(from, enemySq)}',
    );
    g.stepsUsed += 2;
    _removeTrapped(g.board);
    if (g.stepsUsed >= 4) endTurn(g);
    return true;
  }

  static bool boardChanged(ArimaaState g) {
    final start = g.turnStartBoard;
    if (start == null) return false;
    for (var i = 0; i < 64; i++) {
      if (start[i]?.charCode != g.board[i]?.charCode) return true;
    }
    return false;
  }

  static void undoTurn(ArimaaState g) {
    if (g.turnStartBoard == null) return;
    g.board = List<ArimaaPiece?>.from(g.turnStartBoard!);
    g.turnSteps.clear();
    g.stepsUsed = 0;
    g.turnStartBoard = null;
  }

  static bool endTurn(ArimaaState g) {
    if (g.isOver || g.stepsUsed == 0 || !boardChanged(g)) return false;
    final movedSide = g.turn;
    final opp = movedSide == 'g' ? 's' : 'g';
    g.history.add(g.turnSteps.join(' '));
    g.turnSteps.clear();
    g.stepsUsed = 0;
    g.turnStartBoard = null;

    // Check goal line
    for (var c = 0; c < 8; c++) {
      final top = g.board[c];
      if (top != null && top.color == 'g' && top.type == 'R') {
        g.winner = 'g';
        g.endReason = 'goal';
        return true;
      }
      final bot = g.board[56 + c];
      if (bot != null && bot.color == 's' && bot.type == 'R') {
        g.winner = 's';
        g.endReason = 'goal';
        return true;
      }
    }

    // Check rabbit elimination
    final gRabbits =
        g.board.where((p) => p != null && p.color == 'g' && p.type == 'R').length;
    final sRabbits =
        g.board.where((p) => p != null && p.color == 's' && p.type == 'R').length;
    if (sRabbits == 0) {
      g.winner = 'g';
      g.endReason = 'elimination';
      return true;
    }
    if (gRabbits == 0) {
      g.winner = 's';
      g.endReason = 'elimination';
      return true;
    }

    g.turn = opp;
    if (opp == 'g') g.turnNumber += 1;

    // Check immobilization
    var canMove = false;
    for (var i = 0; i < 64; i++) {
      if (stepTargets(g, i).isNotEmpty || pushableEnemies(g, i).isNotEmpty) {
        canMove = true;
        break;
      }
    }
    if (!canMove) {
      g.winner = movedSide;
      g.endReason = 'immobilization';
    }
    return true;
  }

  static String boardToSharpString(List<ArimaaPiece?> board) {
    final sb = StringBuffer();
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final p = board[r * 8 + c];
        sb.write(p?.charCode ?? '.');
      }
    }
    return sb.toString();
  }

  /// Parses `bot_sharp` space-separated step notation like `Ra2n Ec6s` and applies it.
  static int applySharpMoveString(ArimaaState g, String moveStr) {
    final tokens = moveStr.trim().split(RegExp(r'\s+'));
    var applied = 0;
    for (final tok in tokens) {
      if (tok.length != 4 || g.stepsRemaining <= 0 || g.isOver) continue;
      final from = parseSq(tok.substring(1, 3));
      if (from == null) continue;
      final d = tok[3];
      final to = switch (d) {
        'n' => from - 8,
        's' => from + 8,
        'e' => from + 1,
        'w' => from - 1,
        _ => -1,
      };
      if (to < 0 || to >= 64) continue;
      final p = g.board[from];
      if (p == null) continue;
      // Direct legal step
      if (g.board[to] == null) {
        g.turnStartBoard ??= List<ArimaaPiece?>.from(g.board);
        g.board[to] = p;
        g.board[from] = null;
        g.turnSteps.add(tok);
        g.stepsUsed += 1;
        _removeTrapped(g.board);
        applied++;
      }
    }
    if (applied > 0 && g.stepsUsed > 0 && !g.isOver) {
      endTurn(g);
    }
    return applied;
  }

  /// Fast pure-Dart fallback turn generator when `bot_sharp` WASM isn't ready.
  static bool playFallbackTurn(ArimaaState g, int level, {int? seed}) {
    if (g.isOver) return false;
    final rng = math.Random(seed);
    var madeAny = false;
    final goalRow = g.turn == 'g' ? 0 : 7;

    while (g.stepsRemaining > 0 && !g.isOver && g.stepsUsed < 4) {
      final candidates = <(int from, int to, double score)>[];
      for (var sq = 0; sq < 64; sq++) {
        final p = g.board[sq];
        if (p == null || p.color != g.turn) continue;
        for (final to in stepTargets(g, sq)) {
          final tr = to ~/ 8;
          final fr = sq ~/ 8;
          var score = 0.0;
          if (p.type == 'R') {
            score += (g.turn == 'g' ? fr - tr : tr - fr) * 8.0;
            if (tr == goalRow) score += 1000.0;
          } else {
            final dCur = (fr - 3.5).abs() + ((sq % 8) - 3.5).abs();
            final dNext = (tr - 3.5).abs() + ((to % 8) - 3.5).abs();
            score += (dCur - dNext) * 2.5;
          }
          // Avoid stepping onto unprotected trap
          if (ArimaaState.traps.contains(to)) {
            final allies = neighbors(to)
                .where((n) => n != sq && g.board[n]?.color == g.turn)
                .length;
            if (allies == 0) score -= 500.0;
          }
          score += rng.nextDouble() * (9 - level.clamp(1, 8)) * 0.8;
          candidates.add((sq, to, score));
        }
      }
      if (candidates.isEmpty) break;
      candidates.sort((a, b) => b.$3.compareTo(a.$3));
      final pick = candidates.first;
      final before = g.turn;
      applyStep(g, pick.$1, pick.$2);
      madeAny = true;
      if (g.turn != before) return true; // turn auto-ended at 4 steps
    }
    if (madeAny && g.stepsUsed > 0 && !g.isOver) {
      return endTurn(g);
    }
    return madeAny;
  }
}
