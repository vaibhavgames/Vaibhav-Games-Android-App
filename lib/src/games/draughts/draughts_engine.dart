import 'dart:math' as math;

class DraughtsPiece {
  const DraughtsPiece(this.color, {this.king = false});
  final String color; // 'w' | 'b'
  final bool king;
}

class DraughtsMove {
  const DraughtsMove({
    required this.from,
    required this.to,
    this.captures = const [],
    this.path = const [],
    this.promotes = false,
  });

  final int from; // 0..99 (dark squares have (r+c)%2 == 1)
  final int to;
  final List<int> captures;
  final List<int> path;
  final bool promotes;

  String toPdn() {
    final sep = captures.isEmpty ? '-' : 'x';
    return '${DraughtsEngine.squareNumber(from)}$sep${DraughtsEngine.squareNumber(to)}';
  }
}

class DraughtsState {
  DraughtsState({
    List<DraughtsPiece?>? board,
    this.turn = 'w',
    List<String>? history,
    this.winner,
    this.isDraw = false,
  })  : board = board ?? _initialBoard(),
        history = history ?? <String>[];

  final List<DraughtsPiece?> board;
  String turn;
  final List<String> history;
  String? winner;
  bool isDraw;

  bool get isOver => winner != null || isDraw;

  static List<DraughtsPiece?> _initialBoard() {
    final b = List<DraughtsPiece?>.filled(100, null);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 10; c++) {
        if ((r + c) % 2 == 1) b[r * 10 + c] = const DraughtsPiece('b');
      }
    }
    for (var r = 6; r < 10; r++) {
      for (var c = 0; c < 10; c++) {
        if ((r + c) % 2 == 1) b[r * 10 + c] = const DraughtsPiece('w');
      }
    }
    return b;
  }

  DraughtsState clone() => DraughtsState(
        board: List<DraughtsPiece?>.from(board),
        turn: turn,
        history: List<String>.from(history),
        winner: winner,
        isDraw: isDraw,
      );

  DraughtsState stateAtPly(int ply) {
    final s = DraughtsState();
    final n = ply.clamp(0, history.length);
    for (var i = 0; i < n; i++) {
      final m = DraughtsEngine.parsePdnToken(s, history[i]);
      if (m != null) DraughtsEngine.applyMove(s, m);
    }
    return s;
  }
}

abstract final class DraughtsEngine {
  static const List<(int, int)> _diagDirs = [
    (-1, -1),
    (-1, 1),
    (1, -1),
    (1, 1),
  ];

  /// International 1..50 dark square numbering (top-left dark sq = 1).
  static int squareNumber(int sq) {
    final r = sq ~/ 10;
    final c = sq % 10;
    return r * 5 + (c ~/ 2) + 1;
  }

  static String toScanHubPos(DraughtsState g) {
    final sb = StringBuffer(g.turn == 'w' ? 'W' : 'B');
    for (var sq = 0; sq < 100; sq++) {
      final r = sq ~/ 10;
      final c = sq % 10;
      if ((r + c) % 2 != 1) continue;
      final p = g.board[sq];
      if (p == null) {
        sb.write('e');
      } else if (p.color == 'w') {
        sb.write(p.king ? 'W' : 'w');
      } else {
        sb.write(p.king ? 'B' : 'b');
      }
    }
    return sb.toString();
  }

  static DraughtsMove? parseScanHubMove(DraughtsState g, String hubMove) {
    final legal = legalMoves(g);
    final str = hubMove.trim();
    if (str.contains('-')) {
      final parts = str.split('-').map(int.tryParse).toList();
      if (parts.length == 2 && parts[0] != null && parts[1] != null) {
        for (final m in legal) {
          if (m.captures.isEmpty &&
              squareNumber(m.from) == parts[0] &&
              squareNumber(m.to) == parts[1]) {
            return m;
          }
        }
      }
    } else if (str.contains('x')) {
      final parts = str.split('x').map(int.tryParse).whereType<int>().toList();
      if (parts.length >= 2) {
        final fromNum = parts[0];
        final toNum = parts[1];
        final capSet = parts.sublist(2).toSet();
        for (final m in legal) {
          if (squareNumber(m.from) == fromNum &&
              squareNumber(m.to) == toNum &&
              (capSet.isEmpty ||
                  m.captures.map(squareNumber).toSet().containsAll(capSet))) {
            return m;
          }
        }
      }
    }
    return null;
  }

  static DraughtsMove? parsePdnToken(DraughtsState g, String token) {
    return parseScanHubMove(g, token);
  }

  static List<DraughtsMove> legalMoves(DraughtsState g) {
    if (g.isOver) return const [];
    final side = g.turn;
    final captures = <DraughtsMove>[];
    final maxCap = _findMaxCaptures(g.board, side, captures);
    if (maxCap > 0) {
      return captures.where((m) => m.captures.length == maxCap).toList();
    }

    final quiet = <DraughtsMove>[];
    for (var sq = 0; sq < 100; sq++) {
      final p = g.board[sq];
      if (p == null || p.color != side) continue;
      final r = sq ~/ 10;
      final c = sq % 10;
      if (p.king) {
        for (final (dr, dc) in _diagDirs) {
          var nr = r + dr, nc = c + dc;
          while (nr >= 0 && nr < 10 && nc >= 0 && nc < 10) {
            final dst = nr * 10 + nc;
            if (g.board[dst] != null) break;
            quiet.add(DraughtsMove(from: sq, to: dst, path: [sq, dst]));
            nr += dr;
            nc += dc;
          }
        }
      } else {
        final dr = side == 'w' ? -1 : 1;
        for (final dc in const [-1, 1]) {
          final nr = r + dr, nc = c + dc;
          if (nr < 0 || nr >= 10 || nc < 0 || nc >= 10) continue;
          final dst = nr * 10 + nc;
          if (g.board[dst] == null) {
            final promotes = (side == 'w' && nr == 0) || (side == 'b' && nr == 9);
            quiet.add(
              DraughtsMove(from: sq, to: dst, path: [sq, dst], promotes: promotes),
            );
          }
        }
      }
    }
    return quiet;
  }

  static int _findMaxCaptures(
    List<DraughtsPiece?> board,
    String side,
    List<DraughtsMove> out,
  ) {
    var best = 0;
    for (var sq = 0; sq < 100; sq++) {
      final p = board[sq];
      if (p == null || p.color != side) continue;
      final local = <DraughtsMove>[];
      _dfsCaptures(board, sq, sq, p, const [], [sq], local);
      for (final m in local) {
        if (m.captures.length > best) best = m.captures.length;
        out.add(m);
      }
    }
    return best;
  }

  static void _dfsCaptures(
    List<DraughtsPiece?> board,
    int origin,
    int cur,
    DraughtsPiece piece,
    List<int> captured,
    List<int> path,
    List<DraughtsMove> out,
  ) {
    final opp = piece.color == 'w' ? 'b' : 'w';
    final r = cur ~/ 10;
    final c = cur % 10;
    var extended = false;

    if (piece.king) {
      for (final (dr, dc) in _diagDirs) {
        var nr = r + dr, nc = c + dc;
        int? enemySq;
        while (nr >= 0 && nr < 10 && nc >= 0 && nc < 10) {
          final sq = nr * 10 + nc;
          final occ = board[sq];
          if (occ == null) {
            if (enemySq != null) {
              extended = true;
              final nextBoard = List<DraughtsPiece?>.from(board);
              nextBoard[cur] = null;
              nextBoard[sq] = piece;
              _dfsCaptures(
                nextBoard,
                origin,
                sq,
                piece,
                [...captured, enemySq],
                [...path, sq],
                out,
              );
            }
          } else if (occ.color == opp &&
              enemySq == null &&
              !captured.contains(sq)) {
            enemySq = sq;
          } else {
            break;
          }
          nr += dr;
          nc += dc;
        }
      }
    } else {
      for (final (dr, dc) in _diagDirs) {
        final er = r + dr, ec = c + dc;
        final lr = r + dr * 2, lc = c + dc * 2;
        if (lr < 0 || lr >= 10 || lc < 0 || lc >= 10) continue;
        final eSq = er * 10 + ec;
        final lSq = lr * 10 + lc;
        final enemy = board[eSq];
        if (enemy != null &&
            enemy.color == opp &&
            !captured.contains(eSq) &&
            board[lSq] == null) {
          extended = true;
          final nextBoard = List<DraughtsPiece?>.from(board);
          nextBoard[cur] = null;
          nextBoard[lSq] = piece;
          _dfsCaptures(
            nextBoard,
            origin,
            lSq,
            piece,
            [...captured, eSq],
            [...path, lSq],
            out,
          );
        }
      }
    }

    if (!extended && captured.isNotEmpty) {
      final toRow = cur ~/ 10;
      final promotes = !piece.king &&
          ((piece.color == 'w' && toRow == 0) ||
              (piece.color == 'b' && toRow == 9));
      out.add(
        DraughtsMove(
          from: origin,
          to: cur,
          captures: captured,
          path: path,
          promotes: promotes,
        ),
      );
    }
  }

  static bool applyMove(DraughtsState g, DraughtsMove m) {
    if (g.isOver) return false;
    final p = g.board[m.from];
    if (p == null) return false;
    g.board[m.from] = null;
    for (final cap in m.captures) {
      g.board[cap] = null;
    }
    final toRow = m.to ~/ 10;
    final promotes = !p.king &&
        ((p.color == 'w' && toRow == 0) || (p.color == 'b' && toRow == 9));
    g.board[m.to] = DraughtsPiece(p.color, king: p.king || promotes);
    g.history.add(m.toPdn());
    g.turn = g.turn == 'w' ? 'b' : 'w';
    if (legalMoves(g).isEmpty) {
      g.winner = g.turn == 'w' ? 'b' : 'w';
    }
    return true;
  }

  static ({int white, int black}) counts(DraughtsState g) {
    var w = 0, b = 0;
    for (final p in g.board) {
      if (p?.color == 'w') w++;
      if (p?.color == 'b') b++;
    }
    return (white: w, black: b);
  }

  static String toPdn(DraughtsState g) {
    final sb = StringBuffer()
      ..writeln('[Event "Vaibhav Games Offline Match"]')
      ..writeln('[GameType "20"]')
      ..writeln();
    for (var i = 0; i < g.history.length; i++) {
      if (i % 2 == 0) sb.write('${i ~/ 2 + 1}. ');
      sb.write('${g.history[i]} ');
    }
    return sb.toString().trim();
  }

  /// Pure-Dart fallback AI used if Scan 3.1 WASM isn't ready.
  static DraughtsMove? chooseFallbackMove(DraughtsState g, int level, {int? seed}) {
    final rng = math.Random(seed);
    final moves = legalMoves(g);
    if (moves.isEmpty) return null;
    final lvl = level.clamp(1, 8);
    if (lvl == 1) return moves[rng.nextInt(moves.length)];
    final depth = lvl <= 3 ? 2 : (lvl <= 6 ? 3 : 4);
    var bestScore = -100000;
    final best = <DraughtsMove>[];
    for (final m in moves) {
      final sim = g.clone();
      applyMove(sim, m);
      final sc = -_negamax(sim, depth - 1, -100000, 100000);
      if (sc > bestScore) {
        bestScore = sc;
        best
          ..clear()
          ..add(m);
      } else if (sc == bestScore) {
        best.add(m);
      }
    }
    return best[rng.nextInt(best.length)];
  }

  static int _negamax(DraughtsState g, int depth, int alpha, int beta) {
    if (g.winner != null) return g.winner == g.turn ? 10000 : -10000;
    if (depth == 0) return _eval(g);
    final moves = legalMoves(g);
    if (moves.isEmpty) return -10000;
    var best = -100000;
    for (final m in moves) {
      final sim = g.clone();
      applyMove(sim, m);
      final sc = -_negamax(sim, depth - 1, -beta, -alpha);
      if (sc > best) best = sc;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }

  static int _eval(DraughtsState g) {
    var score = 0;
    for (var i = 0; i < 100; i++) {
      final p = g.board[i];
      if (p == null) continue;
      final r = i ~/ 10;
      final adv = p.color == 'w' ? (9 - r) : r;
      final v = (p.king ? 340 : 100) + (p.king ? 0 : adv * 4);
      score += p.color == g.turn ? v : -v;
    }
    return score;
  }
}
