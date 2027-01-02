import 'dart:math' as math;

class ShogiPiece {
  const ShogiPiece({
    required this.color, // 'b' (Sente) | 'w' (Gote)
    required this.type, // K,R,B,G,S,N,L,P
    this.promoted = false,
  });

  final String color;
  final String type;
  final bool promoted;

  ShogiPiece copyWith({String? color, String? type, bool? promoted}) =>
      ShogiPiece(
        color: color ?? this.color,
        type: type ?? this.type,
        promoted: promoted ?? this.promoted,
      );

  bool get canPromote =>
      !promoted && type != 'K' && type != 'G';

  String toSfen() {
    final base = promoted ? '+$type' : type;
    return color == 'b' ? base : base.toLowerCase();
  }
}

class ShogiMove {
  const ShogiMove({
    required this.to,
    this.from,
    this.dropType,
    this.promote = false,
  });

  final int to;
  final int? from;
  final String? dropType;
  final bool promote;

  bool get isDrop => dropType != null;

  String toUsi() {
    const files = '987654321';
    const ranks = 'abcdefghi';
    final tr = to ~/ 9;
    final tc = to % 9;
    final dest = '${files[tc]}${ranks[tr]}';
    if (isDrop) return '$dropType*$dest';
    final fr = from! ~/ 9;
    final fc = from! % 9;
    return '${files[fc]}${ranks[fr]}$dest${promote ? '+' : ''}';
  }
}

class ShogiState {
  ShogiState({
    List<ShogiPiece?>? board,
    Map<String, Map<String, int>>? hands,
    this.turn = 'b',
    List<String>? history,
    this.winner,
    this.endReason,
  })  : board = board ?? _initialBoard(),
        hands = hands ??
            {
              'b': <String, int>{},
              'w': <String, int>{},
            },
        history = history ?? <String>[];

  final List<ShogiPiece?> board;
  final Map<String, Map<String, int>> hands;
  String turn;
  final List<String> history;
  String? winner;
  String? endReason;

  bool get isOver => winner != null;

  static List<ShogiPiece?> _initialBoard() {
    final b = List<ShogiPiece?>.filled(81, null);
    const back = ['L', 'N', 'S', 'G', 'K', 'G', 'S', 'N', 'L'];
    for (var c = 0; c < 9; c++) {
      b[c] = ShogiPiece(color: 'w', type: back[c]);
      b[72 + c] = ShogiPiece(color: 'b', type: back[c]);
      b[18 + c] = const ShogiPiece(color: 'w', type: 'P');
      b[54 + c] = const ShogiPiece(color: 'b', type: 'P');
    }
    b[9 + 1] = const ShogiPiece(color: 'w', type: 'R');
    b[9 + 7] = const ShogiPiece(color: 'w', type: 'B');
    b[63 + 1] = const ShogiPiece(color: 'b', type: 'B');
    b[63 + 7] = const ShogiPiece(color: 'b', type: 'R');
    return b;
  }

  ShogiState clone() => ShogiState(
        board: List<ShogiPiece?>.from(board),
        hands: {
          'b': Map<String, int>.from(hands['b']!),
          'w': Map<String, int>.from(hands['w']!),
        },
        turn: turn,
        history: List<String>.from(history),
        winner: winner,
        endReason: endReason,
      );

  ShogiState stateAtPly(int ply) {
    final s = ShogiState();
    final clamped = ply.clamp(0, history.length);
    for (var i = 0; i < clamped; i++) {
      final m = ShogiEngine.parseUsi(history[i]);
      if (m != null) ShogiEngine.applyMove(s, m);
    }
    return s;
  }
}

abstract final class ShogiEngine {
  static const List<String> handOrder = ['R', 'B', 'G', 'S', 'N', 'L', 'P'];
  static const Map<String, int> pieceValues = {
    'P': 100,
    'L': 320,
    'N': 340,
    'S': 500,
    'G': 580,
    'B': 850,
    'R': 980,
    'K': 20000,
  };

  static int valueOf(ShogiPiece p) {
    final base = pieceValues[p.type] ?? 0;
    if (!p.promoted) return base;
    return switch (p.type) {
      'P' => 520,
      'L' => 540,
      'N' => 550,
      'S' => 560,
      'B' => 1150,
      'R' => 1300,
      _ => base,
    };
  }

  static ShogiMove? parseUsi(String usi) {
    const files = '987654321';
    const ranks = 'abcdefghi';
    final s = usi.trim();
    if (s.length == 4 && s[1] == '*') {
      final tc = files.indexOf(s[2]);
      final tr = ranks.indexOf(s[3]);
      if (tc < 0 || tr < 0) return null;
      return ShogiMove(to: tr * 9 + tc, dropType: s[0].toUpperCase());
    }
    if (s.length >= 4) {
      final fc = files.indexOf(s[0]);
      final fr = ranks.indexOf(s[1]);
      final tc = files.indexOf(s[2]);
      final tr = ranks.indexOf(s[3]);
      if (fc < 0 || fr < 0 || tc < 0 || tr < 0) return null;
      return ShogiMove(
        from: fr * 9 + fc,
        to: tr * 9 + tc,
        promote: s.endsWith('+'),
      );
    }
    return null;
  }

  static String toSfen(ShogiState state) {
    final rows = <String>[];
    for (var r = 0; r < 9; r++) {
      var empty = 0;
      final sb = StringBuffer();
      for (var c = 0; c < 9; c++) {
        final p = state.board[r * 9 + c];
        if (p == null) {
          empty++;
        } else {
          if (empty > 0) {
            sb.write(empty);
            empty = 0;
          }
          sb.write(p.toSfen());
        }
      }
      if (empty > 0) sb.write(empty);
      rows.add(sb.toString());
    }
    final hBuf = StringBuffer();
    for (final side in ['b', 'w']) {
      for (final t in handOrder) {
        final cnt = state.hands[side]![t] ?? 0;
        if (cnt > 0) {
          if (cnt > 1) hBuf.write(cnt);
          hBuf.write(side == 'b' ? t : t.toLowerCase());
        }
      }
    }
    final handStr = hBuf.isEmpty ? '-' : hBuf.toString();
    return '${rows.join('/')} ${state.turn} $handStr ${state.history.length + 1}';
  }

  static bool _inPromoZone(String side, int row) =>
      side == 'b' ? row <= 2 : row >= 6;

  static bool _mustPromote(String side, String type, int toRow) {
    if (side == 'b') {
      if ((type == 'P' || type == 'L') && toRow == 0) return true;
      if (type == 'N' && toRow <= 1) return true;
    } else {
      if ((type == 'P' || type == 'L') && toRow == 8) return true;
      if (type == 'N' && toRow >= 7) return true;
    }
    return false;
  }

  static List<int> _pseudoTargets(List<ShogiPiece?> board, int from, ShogiPiece p) {
    final r = from ~/ 9;
    final c = from % 9;
    final dir = p.color == 'b' ? -1 : 1;
    final out = <int>[];

    void step(int dr, int dc) {
      final nr = r + dr;
      final nc = c + dc;
      if (nr < 0 || nr >= 9 || nc < 0 || nc >= 9) return;
      final occ = board[nr * 9 + nc];
      if (occ == null || occ.color != p.color) out.add(nr * 9 + nc);
    }

    void slide(int dr, int dc) {
      var nr = r + dr;
      var nc = c + dc;
      while (nr >= 0 && nr < 9 && nc >= 0 && nc < 9) {
        final occ = board[nr * 9 + nc];
        if (occ == null) {
          out.add(nr * 9 + nc);
        } else {
          if (occ.color != p.color) out.add(nr * 9 + nc);
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    void gold() {
      step(dir, -1);
      step(dir, 0);
      step(dir, 1);
      step(0, -1);
      step(0, 1);
      step(-dir, 0);
    }

    if (p.promoted && (p.type == 'P' || p.type == 'L' || p.type == 'N' || p.type == 'S')) {
      gold();
      return out;
    }

    switch (p.type) {
      case 'P':
        step(dir, 0);
      case 'L':
        slide(dir, 0);
      case 'N':
        step(dir * 2, -1);
        step(dir * 2, 1);
      case 'S':
        step(dir, -1);
        step(dir, 0);
        step(dir, 1);
        step(-dir, -1);
        step(-dir, 1);
      case 'G':
        gold();
      case 'K':
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr != 0 || dc != 0) step(dr, dc);
          }
        }
      case 'B':
        slide(-1, -1);
        slide(-1, 1);
        slide(1, -1);
        slide(1, 1);
        if (p.promoted) {
          step(-1, 0);
          step(1, 0);
          step(0, -1);
          step(0, 1);
        }
      case 'R':
        slide(-1, 0);
        slide(1, 0);
        slide(0, -1);
        slide(0, 1);
        if (p.promoted) {
          step(-1, -1);
          step(-1, 1);
          step(1, -1);
          step(1, 1);
        }
    }
    return out;
  }

  static bool isInCheck(List<ShogiPiece?> board, String side) {
    final opp = side == 'b' ? 'w' : 'b';
    var kingSq = -1;
    for (var i = 0; i < 81; i++) {
      final p = board[i];
      if (p != null && p.color == side && p.type == 'K') {
        kingSq = i;
        break;
      }
    }
    if (kingSq < 0) return true;
    for (var i = 0; i < 81; i++) {
      final p = board[i];
      if (p == null || p.color != opp) continue;
      if (_pseudoTargets(board, i, p).contains(kingSq)) return true;
    }
    return false;
  }

  static bool _hasUnpromotedPawnInCol(List<ShogiPiece?> board, String side, int col) {
    for (var r = 0; r < 9; r++) {
      final p = board[r * 9 + col];
      if (p != null && p.color == side && p.type == 'P' && !p.promoted) {
        return true;
      }
    }
    return false;
  }

  static List<ShogiMove> legalMoves(ShogiState state, {bool skipUchifuzume = false}) {
    if (state.isOver) return const [];
    final side = state.turn;
    final out = <ShogiMove>[];

    // Board moves
    for (var i = 0; i < 81; i++) {
      final p = state.board[i];
      if (p == null || p.color != side) continue;
      final fr = i ~/ 9;
      for (final to in _pseudoTargets(state.board, i, p)) {
        final tr = to ~/ 9;
        final canP = p.canPromote && (_inPromoZone(side, fr) || _inPromoZone(side, tr));
        final mustP = p.canPromote && _mustPromote(side, p.type, tr);
        final variants = mustP
            ? const [true]
            : (canP ? const [false, true] : const [false]);
        for (final prom in variants) {
          final sim = List<ShogiPiece?>.from(state.board);
          sim[to] = prom ? p.copyWith(promoted: true) : p;
          sim[i] = null;
          if (!isInCheck(sim, side)) {
            out.add(ShogiMove(from: i, to: to, promote: prom));
          }
        }
      }
    }

    // Drops
    final hand = state.hands[side]!;
    for (final type in handOrder) {
      if ((hand[type] ?? 0) <= 0) continue;
      for (var to = 0; to < 81; to++) {
        if (state.board[to] != null) continue;
        final tr = to ~/ 9;
        if (_mustPromote(side, type, tr)) continue;
        if (type == 'P' && _hasUnpromotedPawnInCol(state.board, side, to % 9)) {
          continue; // Nifu
        }
        final sim = List<ShogiPiece?>.from(state.board);
        sim[to] = ShogiPiece(color: side, type: type);
        if (isInCheck(sim, side)) continue;
        if (type == 'P' && !skipUchifuzume) {
          final nextState = state.clone();
          _rawApply(nextState, ShogiMove(to: to, dropType: type));
          if (isInCheck(nextState.board, nextState.turn) &&
              legalMoves(nextState, skipUchifuzume: true).isEmpty) {
            continue; // Uchifuzume
          }
        }
        out.add(ShogiMove(to: to, dropType: type));
      }
    }

    return out;
  }

  static void _rawApply(ShogiState state, ShogiMove move) {
    final side = state.turn;
    final opp = side == 'b' ? 'w' : 'b';
    if (move.isDrop) {
      final t = move.dropType!;
      state.board[move.to] = ShogiPiece(color: side, type: t);
      state.hands[side]![t] = (state.hands[side]![t] ?? 1) - 1;
    } else {
      final captured = state.board[move.to];
      if (captured != null && captured.type != 'K') {
        state.hands[side]![captured.type] =
            (state.hands[side]![captured.type] ?? 0) + 1;
      }
      final moving = state.board[move.from!]!;
      state.board[move.to] =
          move.promote ? moving.copyWith(promoted: true) : moving;
      state.board[move.from!] = null;
    }
    state.history.add(move.toUsi());
    state.turn = opp;
  }

  static bool applyMove(ShogiState state, ShogiMove move) {
    if (state.isOver) return false;
    _rawApply(state, move);
    if (legalMoves(state).isEmpty) {
      state.winner = state.turn == 'b' ? 'w' : 'b';
      state.endReason = isInCheck(state.board, state.turn) ? 'checkmate' : 'no_moves';
    }
    return true;
  }

  static int evaluate(ShogiState state, String side) {
    var score = 0;
    for (var i = 0; i < 81; i++) {
      final p = state.board[i];
      if (p == null) continue;
      final r = i ~/ 9;
      final adv = p.color == 'b' ? (8 - r) * 6 : r * 6;
      final v = valueOf(p) + (p.type == 'K' ? 0 : adv);
      score += p.color == side ? v : -v;
    }
    for (final s in ['b', 'w']) {
      final hand = state.hands[s]!;
      var hv = 0;
      for (final e in hand.entries) {
        hv += ((pieceValues[e.key] ?? 0) * 1.08 * e.value).round();
      }
      score += s == side ? hv : -hv;
    }
    return score;
  }

  static ShogiMove? chooseAiMove(ShogiState state, int level, {int? seed}) {
    final rng = math.Random(seed);
    final moves = legalMoves(state);
    if (moves.isEmpty) return null;
    final lvl = level.clamp(1, 8);
    if (lvl == 1) return moves[rng.nextInt(moves.length)];

    // Order captures & promotions first for crisp alpha-beta pruning.
    moves.sort((a, b) {
      final ca = state.board[a.to] != null ? valueOf(state.board[a.to]!) : 0;
      final cb = state.board[b.to] != null ? valueOf(state.board[b.to]!) : 0;
      final pa = a.promote ? 180 : 0;
      final pb = b.promote ? 180 : 0;
      return (cb + pb).compareTo(ca + pa);
    });

    final depth = lvl <= 3 ? 1 : (lvl <= 6 ? 2 : 3);
    final maxRoot = lvl <= 3 ? 28 : 44;
    var bestScore = -10000000;
    final bestMoves = <ShogiMove>[];

    for (final m in moves.take(maxRoot)) {
      final sim = state.clone();
      _rawApply(sim, m);
      final sc = -_negamax(sim, depth - 1, -10000000, 10000000);
      if (sc > bestScore) {
        bestScore = sc;
        bestMoves
          ..clear()
          ..add(m);
      } else if (sc == bestScore) {
        bestMoves.add(m);
      }
    }
    if (lvl <= 3 && moves.length > 1 && rng.nextDouble() < (4 - lvl) * 0.2) {
      return moves[rng.nextInt(math.min(6, moves.length))];
    }
    return bestMoves.isNotEmpty
        ? bestMoves[rng.nextInt(bestMoves.length)]
        : moves.first;
  }

  static int _negamax(ShogiState state, int depth, int alpha, int beta) {
    if (depth == 0) return evaluate(state, state.turn);
    final moves = legalMoves(state, skipUchifuzume: true);
    if (moves.isEmpty) return -999999;

    moves.sort((a, b) {
      final ca = state.board[a.to] != null ? valueOf(state.board[a.to]!) : 0;
      final cb = state.board[b.to] != null ? valueOf(state.board[b.to]!) : 0;
      return cb.compareTo(ca);
    });

    var best = -10000000;
    for (final m in moves.take(26)) {
      final sim = state.clone();
      _rawApply(sim, m);
      final sc = -_negamax(sim, depth - 1, -beta, -alpha);
      if (sc > best) best = sc;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }
}
