import 'dart:math' as math;

class TttState {
  TttState({
    List<String?>? board,
    this.turn = 'X',
    List<int>? history,
    this.winner,
    this.winLine,
    this.isDraw = false,
  })  : board = board ?? List<String?>.filled(9, null),
        history = history ?? <int>[];

  final List<String?> board;
  String turn;
  final List<int> history;
  String? winner;
  List<int>? winLine;
  bool isDraw;

  bool get isOver => winner != null || isDraw;

  TttState clone() => TttState(
        board: List<String?>.from(board),
        turn: turn,
        history: List<int>.from(history),
        winner: winner,
        winLine: winLine == null ? null : List<int>.from(winLine!),
        isDraw: isDraw,
      );

  TttState stateAtPly(int ply) {
    final s = TttState();
    final clamped = ply.clamp(0, history.length);
    for (var i = 0; i < clamped; i++) {
      TttEngine.applyMove(s, history[i]);
    }
    return s;
  }
}

abstract final class TttEngine {
  static const List<List<int>> lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  static String cellLabel(int idx) {
    const files = ['a', 'b', 'c'];
    final r = idx ~/ 3;
    final c = idx % 3;
    return '${files[c]}${3 - r}';
  }

  static int? parseMoveLabel(String label) {
    final s = label.trim().toLowerCase();
    if (s.length == 1) {
      final n = int.tryParse(s);
      if (n != null && n >= 0 && n < 9) return n;
    }
    if (s.length == 2) {
      final c = 'abc'.indexOf(s[0]);
      final rank = int.tryParse(s[1]);
      if (c >= 0 && rank != null && rank >= 1 && rank <= 3) {
        return (3 - rank) * 3 + c;
      }
    }
    return null;
  }

  static bool applyMove(TttState state, int idx) {
    if (state.isOver || idx < 0 || idx >= 9 || state.board[idx] != null) {
      return false;
    }
    state.board[idx] = state.turn;
    state.history.add(idx);
    final found = findWinner(state.board);
    if (found != null) {
      state.winner = found.symbol;
      state.winLine = found.line;
    } else if (state.board.every((c) => c != null)) {
      state.isDraw = true;
    } else {
      state.turn = state.turn == 'X' ? 'O' : 'X';
    }
    return true;
  }

  static ({String symbol, List<int> line})? findWinner(List<String?> board) {
    for (final line in lines) {
      final a = board[line[0]];
      if (a != null && a == board[line[1]] && a == board[line[2]]) {
        return (symbol: a, line: line);
      }
    }
    return null;
  }

  static List<int> legalMoves(TttState state) => [
        for (var i = 0; i < 9; i++)
          if (state.board[i] == null) i,
      ];

  static int chooseAiMove(TttState state, int level, {math.Random? rng}) {
    final r = rng ?? math.Random();
    final moves = legalMoves(state);
    if (moves.isEmpty) return -1;
    final lvl = level.clamp(1, 8);

    // Random blunder rate drops smoothly as level climbs to 8 (perfect minimax).
    final blunderChance = switch (lvl) {
      1 => 0.78,
      2 => 0.55,
      3 => 0.36,
      4 => 0.22,
      5 => 0.12,
      6 => 0.05,
      7 => 0.015,
      _ => 0.0,
    };
    if (r.nextDouble() < blunderChance) {
      return moves[r.nextInt(moves.length)];
    }

    final ai = state.turn;
    var bestScore = -1000;
    final bestMoves = <int>[];
    final maxDepth = switch (lvl) {
      1 => 1,
      2 => 2,
      3 => 3,
      4 => 4,
      5 => 5,
      _ => 9,
    };

    for (final m in moves) {
      final next = List<String?>.from(state.board);
      next[m] = ai;
      final score = _minimax(
        next,
        ai == 'X' ? 'O' : 'X',
        ai,
        1,
        maxDepth,
        -1000,
        1000,
      );
      if (score > bestScore) {
        bestScore = score;
        bestMoves
          ..clear()
          ..add(m);
      } else if (score == bestScore) {
        bestMoves.add(m);
      }
    }
    return bestMoves[r.nextInt(bestMoves.length)];
  }

  static int _minimax(
    List<String?> board,
    String turn,
    String ai,
    int depth,
    int maxDepth,
    int alpha,
    int beta,
  ) {
    final w = findWinner(board);
    if (w != null) return w.symbol == ai ? 100 - depth : depth - 100;
    if (board.every((c) => c != null) || depth >= maxDepth) return 0;

    final maximizing = turn == ai;
    var best = maximizing ? -1000 : 1000;
    for (var i = 0; i < 9; i++) {
      if (board[i] != null) continue;
      board[i] = turn;
      final score = _minimax(
        board,
        turn == 'X' ? 'O' : 'X',
        ai,
        depth + 1,
        maxDepth,
        alpha,
        beta,
      );
      board[i] = null;
      if (maximizing) {
        if (score > best) best = score;
        if (best > alpha) alpha = best;
      } else {
        if (score < best) best = score;
        if (best < beta) beta = best;
      }
      if (beta <= alpha) break;
    }
    return best;
  }
}
