import 'dart:math' as math;

class ConnectFourState {
  ConnectFourState({
    List<String?>? board,
    this.turn = 'r',
    List<int>? history,
    this.winner,
    this.winCells,
    this.isDraw = false,
  })  : board = board ?? List<String?>.filled(rows * cols, null),
        history = history ?? <int>[];

  static const int rows = 6;
  static const int cols = 7;

  final List<String?> board;
  String turn;
  final List<int> history;
  String? winner;
  List<int>? winCells;
  bool isDraw;

  bool get isOver => winner != null || isDraw;

  String? at(int r, int c) => board[r * cols + c];

  int dropRow(int col) {
    if (col < 0 || col >= cols) return -1;
    for (var r = rows - 1; r >= 0; r--) {
      if (board[r * cols + col] == null) return r;
    }
    return -1;
  }

  ConnectFourState stateAtPly(int ply) {
    final s = ConnectFourState();
    final clamped = ply.clamp(0, history.length);
    for (var i = 0; i < clamped; i++) {
      ConnectFourEngine.applyMove(s, history[i]);
    }
    return s;
  }
}

abstract final class ConnectFourEngine {
  static const int rows = ConnectFourState.rows;
  static const int cols = ConnectFourState.cols;
  static const List<int> colOrder = [3, 2, 4, 1, 5, 0, 6];

  static bool applyMove(ConnectFourState state, int col) {
    if (state.isOver) return false;
    final row = state.dropRow(col);
    if (row < 0) return false;
    final idx = row * cols + col;
    state.board[idx] = state.turn;
    state.history.add(col);
    final win = _findWinAround(state.board, row, col, state.turn);
    if (win != null) {
      state.winner = state.turn;
      state.winCells = win;
    } else if (state.history.length >= rows * cols) {
      state.isDraw = true;
    } else {
      state.turn = state.turn == 'r' ? 'y' : 'r';
    }
    return true;
  }

  static List<int> legalMoves(ConnectFourState state) => [
        for (final c in colOrder)
          if (state.dropRow(c) >= 0) c,
      ];

  static List<int>? _findWinAround(
    List<String?> board,
    int row,
    int col,
    String side,
  ) {
    const dirs = [
      (0, 1),
      (1, 0),
      (1, 1),
      (1, -1),
    ];
    for (final (dr, dc) in dirs) {
      final cells = <int>[row * cols + col];
      for (var step = 1; step < 4; step++) {
        final r = row + dr * step;
        final c = col + dc * step;
        if (r < 0 || r >= rows || c < 0 || c >= cols) break;
        if (board[r * cols + c] != side) break;
        cells.add(r * cols + c);
      }
      for (var step = 1; step < 4; step++) {
        final r = row - dr * step;
        final c = col - dc * step;
        if (r < 0 || r >= rows || c < 0 || c >= cols) break;
        if (board[r * cols + c] != side) break;
        cells.add(r * cols + c);
      }
      if (cells.length >= 4) return cells;
    }
    return null;
  }

  static int chooseAiMove(ConnectFourState state, int level, {int? seed}) {
    final r = math.Random(seed);
    final moves = legalMoves(state);
    if (moves.isEmpty) return -1;
    final lvl = level.clamp(1, 8);
    final ai = state.turn;
    final opp = ai == 'r' ? 'y' : 'r';

    // Always take immediate win on level >= 2
    if (lvl >= 2) {
      for (final c in moves) {
        final row = state.dropRow(c);
        state.board[row * cols + c] = ai;
        final w = _findWinAround(state.board, row, c, ai);
        state.board[row * cols + c] = null;
        if (w != null) return c;
      }
      for (final c in moves) {
        final row = state.dropRow(c);
        state.board[row * cols + c] = opp;
        final w = _findWinAround(state.board, row, c, opp);
        state.board[row * cols + c] = null;
        if (w != null && (lvl >= 3 || r.nextDouble() > 0.35)) return c;
      }
    }

    final depth = switch (lvl) {
      1 => 1,
      2 => 2,
      3 => 3,
      4 => 4,
      5 => 5,
      6 => 6,
      7 => 7,
      _ => 8,
    };

    final heights = List<int>.generate(cols, (c) {
      for (var row = rows - 1; row >= 0; row--) {
        if (state.board[row * cols + c] != null) return row;
      }
      return rows;
    });
    final board = List<String?>.from(state.board);
    final scored = <(int col, int score)>[];
    for (final c in colOrder) {
      if (heights[c] <= 0) continue;
      final row = heights[c] - 1;
      heights[c] = row;
      board[row * cols + c] = ai;
      final sc = -_negamax(board, heights, opp, row, c, depth - 1, -1000000, 1000000);
      board[row * cols + c] = null;
      heights[c] = row + 1;
      scored.add((c, sc));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final noise = lvl <= 2 ? 120 : (lvl <= 4 ? 30 : 0);
    if (noise > 0 && scored.length > 1) {
      final top = scored.first.$2;
      final near = scored.where((e) => top - e.$2 <= noise).toList();
      return near[r.nextInt(near.length)].$1;
    }
    return scored.first.$1;
  }

  static int _negamax(
    List<String?> board,
    List<int> heights,
    String side,
    int lastR,
    int lastC,
    int depth,
    int alpha,
    int beta,
  ) {
    final prevSide = side == 'r' ? 'y' : 'r';
    if (_findWinAround(board, lastR, lastC, prevSide) != null) {
      return -(100000 + depth * 100);
    }
    if (depth == 0) return _evaluate(board, side);

    var best = -1000000;
    var any = false;
    final nextSide = side == 'r' ? 'y' : 'r';
    for (final c in colOrder) {
      if (heights[c] <= 0) continue;
      any = true;
      final row = heights[c] - 1;
      heights[c] = row;
      board[row * cols + c] = side;
      final sc = -_negamax(board, heights, nextSide, row, c, depth - 1, -beta, -alpha);
      board[row * cols + c] = null;
      heights[c] = row + 1;
      if (sc > best) best = sc;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return any ? best : 0;
  }

  static int _evaluate(List<String?> board, String side) {
    final opp = side == 'r' ? 'y' : 'r';
    var score = 0;
    // Center column preference
    for (var r = 0; r < rows; r++) {
      final p = board[r * cols + 3];
      if (p == side) {
        score += 6;
      } else if (p == opp) {
        score -= 6;
      }
    }

    void scoreWindow(String? a, String? b, String? c, String? d) {
      var my = 0, op = 0;
      if (a == side) {
        my++;
      } else if (a == opp) {
        op++;
      }
      if (b == side) {
        my++;
      } else if (b == opp) {
        op++;
      }
      if (c == side) {
        my++;
      } else if (c == opp) {
        op++;
      }
      if (d == side) {
        my++;
      } else if (d == opp) {
        op++;
      }
      if (my > 0 && op > 0) return;
      if (my == 3) {
        score += 50;
      } else if (my == 2) {
        score += 10;
      } else if (op == 3) {
        score -= 60;
      } else if (op == 2) {
        score -= 12;
      }
    }

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (c + 3 < cols) {
          scoreWindow(board[r * cols + c], board[r * cols + c + 1],
              board[r * cols + c + 2], board[r * cols + c + 3]);
        }
        if (r + 3 < rows) {
          scoreWindow(board[r * cols + c], board[(r + 1) * cols + c],
              board[(r + 2) * cols + c], board[(r + 3) * cols + c]);
        }
        if (r + 3 < rows && c + 3 < cols) {
          scoreWindow(board[r * cols + c], board[(r + 1) * cols + c + 1],
              board[(r + 2) * cols + c + 2], board[(r + 3) * cols + c + 3]);
        }
        if (r + 3 < rows && c - 3 >= 0) {
          scoreWindow(board[r * cols + c], board[(r + 1) * cols + c - 1],
              board[(r + 2) * cols + c - 2], board[(r + 3) * cols + c - 3]);
        }
      }
    }
    return score;
  }
}
