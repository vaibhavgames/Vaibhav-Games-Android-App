import 'dart:math' as math;

class OthelloState {
  OthelloState({
    List<String?>? board,
    this.turn = 'b',
    List<String>? history,
    this.winner,
    this.isDraw = false,
  })  : board = board ?? _initialBoard(),
        history = history ?? <String>[];

  static const int size = 8;
  final List<String?> board;
  String turn;
  final List<String> history;
  String? winner;
  bool isDraw;

  bool get isOver => winner != null || isDraw;

  static List<String?> _initialBoard() {
    final b = List<String?>.filled(64, null);
    b[3 * 8 + 3] = 'w';
    b[3 * 8 + 4] = 'b';
    b[4 * 8 + 3] = 'b';
    b[4 * 8 + 4] = 'w';
    return b;
  }

  ({int black, int white}) counts() {
    var b = 0, w = 0;
    for (final c in board) {
      if (c == 'b') {
        b++;
      } else if (c == 'w') {
        w++;
      }
    }
    return (black: b, white: w);
  }

  OthelloState clone() => OthelloState(
        board: List<String?>.from(board),
        turn: turn,
        history: List<String>.from(history),
        winner: winner,
        isDraw: isDraw,
      );

  OthelloState stateAtPly(int ply) {
    final s = OthelloState();
    final clamped = ply.clamp(0, history.length);
    for (var i = 0; i < clamped; i++) {
      final tok = history[i];
      if (tok == 'pass') {
        OthelloEngine.passTurn(s);
      } else {
        final sq = OthelloEngine.parseCoord(tok);
        if (sq != null) OthelloEngine.applyMove(s, sq);
      }
    }
    return s;
  }
}

abstract final class OthelloEngine {
  static const List<(int, int)> _dirs = [
    (-1, -1),
    (-1, 0),
    (-1, 1),
    (0, -1),
    (0, 1),
    (1, -1),
    (1, 0),
    (1, 1),
  ];

  static const List<int> _weights = [
    120, -25, 20, 5, 5, 20, -25, 120,
    -25, -45, -5, -5, -5, -5, -45, -25,
    20, -5, 15, 3, 3, 15, -5, 20,
    5, -5, 3, 3, 3, 3, -5, 5,
    5, -5, 3, 3, 3, 3, -5, 5,
    20, -5, 15, 3, 3, 15, -5, 20,
    -25, -45, -5, -5, -5, -5, -45, -25,
    120, -25, 20, 5, 5, 20, -25, 120,
  ];

  static String coord(int sq) =>
      '${String.fromCharCode(97 + sq % 8)}${sq ~/ 8 + 1}';

  static int? parseCoord(String s) {
    final t = s.trim().toLowerCase();
    if (t.length != 2) return null;
    final c = t.codeUnitAt(0) - 97;
    final r = int.tryParse(t[1]);
    if (c < 0 || c >= 8 || r == null || r < 1 || r > 8) return null;
    return (r - 1) * 8 + c;
  }

  static List<int> flipsFor(List<String?> board, int sq, String side) {
    if (sq < 0 || sq >= 64 || board[sq] != null) return const [];
    final opp = side == 'b' ? 'w' : 'b';
    final r0 = sq ~/ 8;
    final c0 = sq % 8;
    final flips = <int>[];
    for (final (dr, dc) in _dirs) {
      var r = r0 + dr;
      var c = c0 + dc;
      final line = <int>[];
      while (r >= 0 && r < 8 && c >= 0 && c < 8 && board[r * 8 + c] == opp) {
        line.add(r * 8 + c);
        r += dr;
        c += dc;
      }
      if (line.isNotEmpty &&
          r >= 0 &&
          r < 8 &&
          c >= 0 &&
          c < 8 &&
          board[r * 8 + c] == side) {
        flips.addAll(line);
      }
    }
    return flips;
  }

  static List<int> legalMoves(List<String?> board, String side) => [
        for (var sq = 0; sq < 64; sq++)
          if (board[sq] == null && flipsFor(board, sq, side).isNotEmpty) sq,
      ];

  static bool passTurn(OthelloState state) {
    if (state.isOver) return false;
    state.history.add('pass');
    state.turn = state.turn == 'b' ? 'w' : 'b';
    return true;
  }

  static bool applyMove(OthelloState state, int sq) {
    if (state.isOver) return false;
    final flips = flipsFor(state.board, sq, state.turn);
    if (flips.isEmpty) return false;
    state.board[sq] = state.turn;
    for (final f in flips) {
      state.board[f] = state.turn;
    }
    state.history.add(coord(sq));
    final opp = state.turn == 'b' ? 'w' : 'b';
    if (legalMoves(state.board, opp).isNotEmpty) {
      state.turn = opp;
    } else if (legalMoves(state.board, state.turn).isEmpty) {
      final cnt = state.counts();
      if (cnt.black > cnt.white) {
        state.winner = 'b';
      } else if (cnt.white > cnt.black) {
        state.winner = 'w';
      } else {
        state.isDraw = true;
      }
    } else {
      // Opponent has no moves -> automatic pass recorded for clear replay.
      state.history.add('pass');
    }
    return true;
  }

  static int chooseAiMove(OthelloState state, int level, {int? seed}) {
    final rng = math.Random(seed);
    final moves = legalMoves(state.board, state.turn);
    if (moves.isEmpty) return -1;
    final lvl = level.clamp(1, 8);
    if (lvl == 1) return moves[rng.nextInt(moves.length)];

    final empties = state.board.where((c) => c == null).length;
    final exactEndgame = empties <= (lvl >= 7 ? 10 : (lvl >= 5 ? 8 : 0));
    final depth = exactEndgame
        ? empties
        : switch (lvl) {
            2 => 1,
            3 => 2,
            4 => 3,
            5 => 4,
            6 => 4,
            7 => 5,
            _ => 6,
          };

    final side = state.turn;
    var bestScore = -1000000;
    final best = <int>[];
    for (final sq in moves) {
      final next = List<String?>.from(state.board);
      next[sq] = side;
      for (final f in flipsFor(state.board, sq, side)) {
        next[f] = side;
      }
      final sc = -_negamax(
        next,
        side == 'b' ? 'w' : 'b',
        depth - 1,
        -1000000,
        1000000,
        exactEndgame,
      );
      if (sc > bestScore) {
        bestScore = sc;
        best
          ..clear()
          ..add(sq);
      } else if (sc == bestScore) {
        best.add(sq);
      }
    }
    return best[rng.nextInt(best.length)];
  }

  static int _negamax(
    List<String?> board,
    String side,
    int depth,
    int alpha,
    int beta,
    bool exact,
  ) {
    final opp = side == 'b' ? 'w' : 'b';
    final moves = legalMoves(board, side);
    if (moves.isEmpty) {
      if (legalMoves(board, opp).isEmpty) {
        var diff = 0;
        for (final c in board) {
          if (c == side) {
            diff++;
          } else if (c == opp) {
            diff--;
          }
        }
        return exact ? diff * 100 : diff * 1000;
      }
      return -_negamax(board, opp, depth, -beta, -alpha, exact);
    }
    if (depth == 0) return _eval(board, side, exact);

    var best = -1000000;
    for (final sq in moves) {
      final next = List<String?>.from(board);
      next[sq] = side;
      for (final f in flipsFor(board, sq, side)) {
        next[f] = side;
      }
      final sc = -_negamax(next, opp, depth - 1, -beta, -alpha, exact);
      if (sc > best) best = sc;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }

  static int _eval(List<String?> board, String side, bool exact) {
    final opp = side == 'b' ? 'w' : 'b';
    var disc = 0;
    var pos = 0;
    for (var i = 0; i < 64; i++) {
      final c = board[i];
      if (c == side) {
        disc++;
        pos += _weights[i];
      } else if (c == opp) {
        disc--;
        pos -= _weights[i];
      }
    }
    if (exact) return disc * 100;
    final mob =
        legalMoves(board, side).length - legalMoves(board, opp).length;
    return pos + mob * 12 + disc;
  }
}
