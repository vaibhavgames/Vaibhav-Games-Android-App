import 'dart:math' as math;

class ChessPiece {
  const ChessPiece(this.color, this.type);
  final String color; // 'w' | 'b'
  final String type; // P, N, B, R, Q, K

  String get fenChar => color == 'w' ? type : type.toLowerCase();

  static ChessPiece? fromFen(String ch) {
    if (!'pnbrqkPNBRQK'.contains(ch)) return null;
    return ChessPiece(ch == ch.toUpperCase() ? 'w' : 'b', ch.toUpperCase());
  }
}

class ChessMove {
  const ChessMove({
    required this.from,
    required this.to,
    this.promotion,
    this.isCapture = false,
    this.isEnPassant = false,
    this.isCastleKing = false,
    this.isCastleQueen = false,
  });

  final int from; // 0 = a8 .. 63 = h1
  final int to;
  final String? promotion;
  final bool isCapture;
  final bool isEnPassant;
  final bool isCastleKing;
  final bool isCastleQueen;

  String toUci() {
    return '${ChessEngine.sqName(from)}${ChessEngine.sqName(to)}${promotion?.toLowerCase() ?? ''}';
  }
}

class ChessGameState {
  ChessGameState({
    List<ChessPiece?>? board,
    this.turn = 'w',
    this.castleK = true,
    this.castleQ = true,
    this.castlek = true,
    this.castleq = true,
    this.enPassantSq,
    this.halfmoveClock = 0,
    this.fullmoveNumber = 1,
    this.status = 'playing',
    this.winner,
    this.inCheck = false,
    List<String>? uciHistory,
    List<String>? sanHistory,
    Map<String, int>? positionCounts,
  })  : board = board ?? List<ChessPiece?>.filled(64, null),
        uciHistory = uciHistory ?? <String>[],
        sanHistory = sanHistory ?? <String>[],
        positionCounts = positionCounts ?? <String, int>{};

  final List<ChessPiece?> board;
  String turn;
  bool castleK;
  bool castleQ;
  bool castlek;
  bool castleq;
  int? enPassantSq;
  int halfmoveClock;
  int fullmoveNumber;
  String status; // playing | checkmate | stalemate | draw_50 | draw_rep | draw_insuff | timeout | resign
  String? winner;
  bool inCheck;
  final List<String> uciHistory;
  final List<String> sanHistory;
  final Map<String, int> positionCounts;

  bool get isOver => status != 'playing';

  ChessGameState clone() => ChessGameState(
        board: List<ChessPiece?>.from(board),
        turn: turn,
        castleK: castleK,
        castleQ: castleQ,
        castlek: castlek,
        castleq: castleq,
        enPassantSq: enPassantSq,
        halfmoveClock: halfmoveClock,
        fullmoveNumber: fullmoveNumber,
        status: status,
        winner: winner,
        inCheck: inCheck,
        uciHistory: List<String>.from(uciHistory),
        sanHistory: List<String>.from(sanHistory),
        positionCounts: Map<String, int>.from(positionCounts),
      );

  String toFen() => ChessEngine.toFen(this);
}

abstract final class ChessEngine {
  static const String startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  static const Map<String, int> pieceValues = {
    'P': 100,
    'N': 320,
    'B': 330,
    'R': 500,
    'Q': 900,
    'K': 20000,
  };

  static String sqName(int sq) =>
      '${String.fromCharCode(97 + sq % 8)}${8 - sq ~/ 8}';

  static int? parseSq(String s) {
    if (s.length < 2) return null;
    final c = s.codeUnitAt(0) - 97;
    final r = int.tryParse(s[1]);
    if (c < 0 || c >= 8 || r == null || r < 1 || r > 8) return null;
    return (8 - r) * 8 + c;
  }

  static ChessGameState fromFen([String fen = startFen]) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    final board = List<ChessPiece?>.filled(64, null);
    final rows = parts[0].split('/');
    for (var r = 0; r < 8 && r < rows.length; r++) {
      var c = 0;
      for (final ch in rows[r].split('')) {
        final d = int.tryParse(ch);
        if (d != null) {
          c += d;
        } else {
          final p = ChessPiece.fromFen(ch);
          if (p != null && c < 8) board[r * 8 + c] = p;
          c++;
        }
      }
    }
    final turn = parts.length > 1 && parts[1] == 'b' ? 'b' : 'w';
    final castling = parts.length > 2 ? parts[2] : '-';
    final ep = parts.length > 3 && parts[3] != '-' ? parseSq(parts[3]) : null;
    final half = parts.length > 4 ? (int.tryParse(parts[4]) ?? 0) : 0;
    final full = parts.length > 5 ? (int.tryParse(parts[5]) ?? 1) : 1;

    final g = ChessGameState(
      board: board,
      turn: turn,
      castleK: castling.contains('K'),
      castleQ: castling.contains('Q'),
      castlek: castling.contains('k'),
      castleq: castling.contains('q'),
      enPassantSq: ep,
      halfmoveClock: half,
      fullmoveNumber: full,
    );
    g.inCheck = isInCheck(g.board, g.turn);
    final key = repetitionKey(g);
    g.positionCounts[key] = 1;
    _updateEndStatus(g);
    return g;
  }

  static String toFen(ChessGameState g) {
    final rows = <String>[];
    for (var r = 0; r < 8; r++) {
      var empty = 0;
      final sb = StringBuffer();
      for (var c = 0; c < 8; c++) {
        final p = g.board[r * 8 + c];
        if (p == null) {
          empty++;
        } else {
          if (empty > 0) {
            sb.write(empty);
            empty = 0;
          }
          sb.write(p.fenChar);
        }
      }
      if (empty > 0) sb.write(empty);
      rows.add(sb.toString());
    }
    final castle = [
      if (g.castleK) 'K',
      if (g.castleQ) 'Q',
      if (g.castlek) 'k',
      if (g.castleq) 'q',
    ].join();
    final ep = g.enPassantSq != null ? sqName(g.enPassantSq!) : '-';
    return '${rows.join('/')} ${g.turn} ${castle.isEmpty ? '-' : castle} $ep ${g.halfmoveClock} ${g.fullmoveNumber}';
  }

  static String repetitionKey(ChessGameState g) {
    final parts = toFen(g).split(' ');
    return parts.take(4).join(' ');
  }

  static bool isSquareAttacked(
    List<ChessPiece?> board,
    int sq,
    String byColor,
  ) {
    final r = sq ~/ 8;
    final c = sq % 8;

    // Pawns
    final pRow = byColor == 'w' ? r + 1 : r - 1;
    if (pRow >= 0 && pRow < 8) {
      for (final dc in [-1, 1]) {
        final nc = c + dc;
        if (nc >= 0 && nc < 8) {
          final p = board[pRow * 8 + nc];
          if (p != null && p.color == byColor && p.type == 'P') return true;
        }
      }
    }

    // Knights
    const kOffsets = [
      (-2, -1), (-2, 1), (-1, -2), (-1, 2),
      (1, -2), (1, 2), (2, -1), (2, 1),
    ];
    for (final (dr, dc) in kOffsets) {
      final nr = r + dr, nc = c + dc;
      if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr * 8 + nc];
        if (p != null && p.color == byColor && p.type == 'N') return true;
      }
    }

    // King
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr, nc = c + dc;
        if (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
          final p = board[nr * 8 + nc];
          if (p != null && p.color == byColor && p.type == 'K') return true;
        }
      }
    }

    // Diagonals (B, Q)
    for (final (dr, dc) in const [(-1, -1), (-1, 1), (1, -1), (1, 1)]) {
      var nr = r + dr, nc = c + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr * 8 + nc];
        if (p != null) {
          if (p.color == byColor && (p.type == 'B' || p.type == 'Q')) return true;
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    // Orthogonals (R, Q)
    for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      var nr = r + dr, nc = c + dc;
      while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
        final p = board[nr * 8 + nc];
        if (p != null) {
          if (p.color == byColor && (p.type == 'R' || p.type == 'Q')) return true;
          break;
        }
        nr += dr;
        nc += dc;
      }
    }

    return false;
  }

  static int findKing(List<ChessPiece?> board, String color) {
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p != null && p.color == color && p.type == 'K') return i;
    }
    return -1;
  }

  static bool isInCheck(List<ChessPiece?> board, String color) {
    final k = findKing(board, color);
    if (k < 0) return true;
    return isSquareAttacked(board, k, color == 'w' ? 'b' : 'w');
  }

  static List<ChessMove> legalMoves(ChessGameState g) {
    if (g.isOver) return const [];
    final side = g.turn;
    final opp = side == 'w' ? 'b' : 'w';
    final pseudo = <ChessMove>[];

    for (var sq = 0; sq < 64; sq++) {
      final p = g.board[sq];
      if (p == null || p.color != side) continue;
      final r = sq ~/ 8;
      final c = sq % 8;

      switch (p.type) {
        case 'P':
          final dir = side == 'w' ? -1 : 1;
          final startRow = side == 'w' ? 6 : 1;
          final promoRow = side == 'w' ? 0 : 7;
          final nr = r + dir;
          if (nr >= 0 && nr < 8) {
            final one = nr * 8 + c;
            if (g.board[one] == null) {
              if (nr == promoRow) {
                for (final pr in const ['Q', 'R', 'B', 'N']) {
                  pseudo.add(ChessMove(from: sq, to: one, promotion: pr));
                }
              } else {
                pseudo.add(ChessMove(from: sq, to: one));
                if (r == startRow) {
                  final two = (r + dir * 2) * 8 + c;
                  if (g.board[two] == null) {
                    pseudo.add(ChessMove(from: sq, to: two));
                  }
                }
              }
            }
            for (final dc in const [-1, 1]) {
              final nc = c + dc;
              if (nc < 0 || nc >= 8) continue;
              final dst = nr * 8 + nc;
              final occ = g.board[dst];
              if (occ != null && occ.color == opp) {
                if (nr == promoRow) {
                  for (final pr in const ['Q', 'R', 'B', 'N']) {
                    pseudo.add(
                      ChessMove(
                        from: sq,
                        to: dst,
                        promotion: pr,
                        isCapture: true,
                      ),
                    );
                  }
                } else {
                  pseudo.add(ChessMove(from: sq, to: dst, isCapture: true));
                }
              } else if (g.enPassantSq == dst) {
                pseudo.add(
                  ChessMove(
                    from: sq,
                    to: dst,
                    isCapture: true,
                    isEnPassant: true,
                  ),
                );
              }
            }
          }
        case 'N':
          const offsets = [
            (-2, -1), (-2, 1), (-1, -2), (-1, 2),
            (1, -2), (1, 2), (2, -1), (2, 1),
          ];
          for (final (dr, dc) in offsets) {
            final nr = r + dr, nc = c + dc;
            if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) continue;
            final dst = nr * 8 + nc;
            final occ = g.board[dst];
            if (occ == null || occ.color == opp) {
              pseudo.add(ChessMove(from: sq, to: dst, isCapture: occ != null));
            }
          }
        case 'B':
        case 'R':
        case 'Q':
          final dirs = <(int, int)>[
            if (p.type == 'B' || p.type == 'Q') ...const [(-1, -1), (-1, 1), (1, -1), (1, 1)],
            if (p.type == 'R' || p.type == 'Q') ...const [(-1, 0), (1, 0), (0, -1), (0, 1)],
          ];
          for (final (dr, dc) in dirs) {
            var nr = r + dr, nc = c + dc;
            while (nr >= 0 && nr < 8 && nc >= 0 && nc < 8) {
              final dst = nr * 8 + nc;
              final occ = g.board[dst];
              if (occ == null) {
                pseudo.add(ChessMove(from: sq, to: dst));
              } else {
                if (occ.color == opp) {
                  pseudo.add(ChessMove(from: sq, to: dst, isCapture: true));
                }
                break;
              }
              nr += dr;
              nc += dc;
            }
          }
        case 'K':
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              if (dr == 0 && dc == 0) continue;
              final nr = r + dr, nc = c + dc;
              if (nr < 0 || nr >= 8 || nc < 0 || nc >= 8) continue;
              final dst = nr * 8 + nc;
              final occ = g.board[dst];
              if (occ == null || occ.color == opp) {
                pseudo.add(ChessMove(from: sq, to: dst, isCapture: occ != null));
              }
            }
          }
          // Castling
          if (!isInCheck(g.board, side)) {
            if (side == 'w' && sq == 60) {
              if (g.castleK &&
                  g.board[61] == null &&
                  g.board[62] == null &&
                  !isSquareAttacked(g.board, 61, 'b') &&
                  !isSquareAttacked(g.board, 62, 'b')) {
                pseudo.add(const ChessMove(from: 60, to: 62, isCastleKing: true));
              }
              if (g.castleQ &&
                  g.board[59] == null &&
                  g.board[58] == null &&
                  g.board[57] == null &&
                  !isSquareAttacked(g.board, 59, 'b') &&
                  !isSquareAttacked(g.board, 58, 'b')) {
                pseudo.add(const ChessMove(from: 60, to: 58, isCastleQueen: true));
              }
            } else if (side == 'b' && sq == 4) {
              if (g.castlek &&
                  g.board[5] == null &&
                  g.board[6] == null &&
                  !isSquareAttacked(g.board, 5, 'w') &&
                  !isSquareAttacked(g.board, 6, 'w')) {
                pseudo.add(const ChessMove(from: 4, to: 6, isCastleKing: true));
              }
              if (g.castleq &&
                  g.board[3] == null &&
                  g.board[2] == null &&
                  g.board[1] == null &&
                  !isSquareAttacked(g.board, 3, 'w') &&
                  !isSquareAttacked(g.board, 2, 'w')) {
                pseudo.add(const ChessMove(from: 4, to: 2, isCastleQueen: true));
              }
            }
          }
      }
    }

    final legal = <ChessMove>[];
    for (final m in pseudo) {
      final sim = List<ChessPiece?>.from(g.board);
      _applyToBoard(sim, m);
      if (!isInCheck(sim, side)) legal.add(m);
    }
    return legal;
  }

  static void _applyToBoard(List<ChessPiece?> board, ChessMove m) {
    final moving = board[m.from]!;
    board[m.from] = null;
    if (m.isEnPassant) {
      final capSq = moving.color == 'w' ? m.to + 8 : m.to - 8;
      board[capSq] = null;
    }
    if (m.isCastleKing) {
      if (moving.color == 'w') {
        board[61] = board[63];
        board[63] = null;
      } else {
        board[5] = board[7];
        board[7] = null;
      }
    } else if (m.isCastleQueen) {
      if (moving.color == 'w') {
        board[59] = board[56];
        board[56] = null;
      } else {
        board[3] = board[0];
        board[0] = null;
      }
    }
    board[m.to] = m.promotion != null ? ChessPiece(moving.color, m.promotion!) : moving;
  }

  static ChessMove? parseUci(ChessGameState g, String uci) {
    final s = uci.trim().toLowerCase();
    if (s.length < 4) return null;
    final from = parseSq(s.substring(0, 2));
    final to = parseSq(s.substring(2, 4));
    final promo = s.length >= 5 ? s[4].toUpperCase() : null;
    if (from == null || to == null) return null;
    for (final m in legalMoves(g)) {
      if (m.from == from && m.to == to && (m.promotion ?? '') == (promo ?? '')) {
        return m;
      }
    }
    return null;
  }

  static String formatSan(ChessGameState g, ChessMove m) {
    if (m.isCastleKing) return 'O-O';
    if (m.isCastleQueen) return 'O-O-O';
    final p = g.board[m.from]!;
    final dest = sqName(m.to);
    final sb = StringBuffer();
    if (p.type == 'P') {
      if (m.isCapture) sb.write('${sqName(m.from)[0]}x');
      sb.write(dest);
      if (m.promotion != null) sb.write('=${m.promotion}');
    } else {
      sb.write(p.type);
      if (m.isCapture) sb.write('x');
      sb.write(dest);
    }
    final next = g.clone();
    _rawApply(next, m);
    if (next.status == 'checkmate') {
      sb.write('#');
    } else if (next.inCheck) {
      sb.write('+');
    }
    return sb.toString();
  }

  static void _rawApply(ChessGameState g, ChessMove m) {
    final moving = g.board[m.from]!;
    _applyToBoard(g.board, m);

    // Update castling rights
    if (moving.type == 'K') {
      if (moving.color == 'w') {
        g.castleK = false;
        g.castleQ = false;
      } else {
        g.castlek = false;
        g.castleq = false;
      }
    }
    if (m.from == 63 || m.to == 63) g.castleK = false;
    if (m.from == 56 || m.to == 56) g.castleQ = false;
    if (m.from == 7 || m.to == 7) g.castlek = false;
    if (m.from == 0 || m.to == 0) g.castleq = false;

    // En passant square
    if (moving.type == 'P' && (m.from - m.to).abs() == 16) {
      g.enPassantSq = (m.from + m.to) ~/ 2;
    } else {
      g.enPassantSq = null;
    }

    if (moving.type == 'P' || m.isCapture) {
      g.halfmoveClock = 0;
    } else {
      g.halfmoveClock += 1;
    }
    if (g.turn == 'b') g.fullmoveNumber += 1;
    g.turn = g.turn == 'w' ? 'b' : 'w';
    g.inCheck = isInCheck(g.board, g.turn);
    final key = repetitionKey(g);
    g.positionCounts[key] = (g.positionCounts[key] ?? 0) + 1;
    _updateEndStatus(g);
  }

  static bool applyMove(ChessGameState g, ChessMove m) {
    if (g.isOver) return false;
    final san = formatSan(g, m);
    final uci = m.toUci();
    _rawApply(g, m);
    g.uciHistory.add(uci);
    g.sanHistory.add(san);
    return true;
  }

  static void _updateEndStatus(ChessGameState g) {
    final moves = legalMoves(g);
    if (moves.isEmpty) {
      if (g.inCheck) {
        g.status = 'checkmate';
        g.winner = g.turn == 'w' ? 'b' : 'w';
      } else {
        g.status = 'stalemate';
      }
      return;
    }
    if (g.halfmoveClock >= 100) {
      g.status = 'draw_50';
      return;
    }
    if ((g.positionCounts[repetitionKey(g)] ?? 0) >= 3) {
      g.status = 'draw_rep';
      return;
    }
    final pieces = g.board.whereType<ChessPiece>().where((p) => p.type != 'K').toList();
    if (pieces.isEmpty ||
        (pieces.length == 1 && (pieces.first.type == 'B' || pieces.first.type == 'N'))) {
      g.status = 'draw_insuff';
    }
  }

  static ChessGameState stateAtPly(List<String> uciMoves, int ply) {
    final g = fromFen();
    final n = ply.clamp(0, uciMoves.length);
    for (var i = 0; i < n; i++) {
      final m = parseUci(g, uciMoves[i]);
      if (m != null) applyMove(g, m);
    }
    return g;
  }

  static ({List<String> wLost, List<String> bLost, int materialDelta})
      capturedInfo(ChessGameState g) {
    final start = {'P': 8, 'N': 2, 'B': 2, 'R': 2, 'Q': 1};
    final wCount = <String, int>{};
    final bCount = <String, int>{};
    var wMat = 0, bMat = 0;
    for (final p in g.board) {
      if (p == null || p.type == 'K') continue;
      if (p.color == 'w') {
        wCount[p.type] = (wCount[p.type] ?? 0) + 1;
        wMat += (pieceValues[p.type] ?? 0) ~/ 100;
      } else {
        bCount[p.type] = (bCount[p.type] ?? 0) + 1;
        bMat += (pieceValues[p.type] ?? 0) ~/ 100;
      }
    }
    final wLost = <String>[];
    final bLost = <String>[];
    for (final t in const ['Q', 'R', 'B', 'N', 'P']) {
      for (var i = 0; i < (start[t]! - (wCount[t] ?? 0)).clamp(0, 8); i++) {
        wLost.add(t);
      }
      for (var i = 0; i < (start[t]! - (bCount[t] ?? 0)).clamp(0, 8); i++) {
        bLost.add(t);
      }
    }
    return (wLost: wLost, bLost: bLost, materialDelta: wMat - bMat);
  }

  static String toPgn(ChessGameState g) {
    final sb = StringBuffer()
      ..writeln('[Event "Vaibhav Games Offline Match"]')
      ..writeln('[Result "${_pgnResult(g)}"]')
      ..writeln();
    for (var i = 0; i < g.sanHistory.length; i++) {
      if (i % 2 == 0) sb.write('${i ~/ 2 + 1}. ');
      sb.write('${g.sanHistory[i]} ');
    }
    sb.write(_pgnResult(g));
    return sb.toString().trim();
  }

  static String _pgnResult(ChessGameState g) {
    if (g.winner == 'w') return '1-0';
    if (g.winner == 'b') return '0-1';
    if (g.isOver) return '1/2-1/2';
    return '*';
  }

  /// Fast pure-Dart fallback AI (used only if Stockfish 19 WASM isn't ready).
  static ChessMove? chooseFallbackMove(ChessGameState g, int level, {int? seed}) {
    final rng = math.Random(seed);
    final moves = legalMoves(g);
    if (moves.isEmpty) return null;
    final lvl = level.clamp(1, 8);
    if (lvl == 1) return moves[rng.nextInt(moves.length)];

    moves.sort((a, b) {
      final ca = g.board[a.to] != null ? (pieceValues[g.board[a.to]!.type] ?? 0) : 0;
      final cb = g.board[b.to] != null ? (pieceValues[g.board[b.to]!.type] ?? 0) : 0;
      return cb.compareTo(ca);
    });

    final depth = lvl <= 3 ? 1 : (lvl <= 5 ? 2 : 3);
    var bestScore = -1000000;
    final best = <ChessMove>[];
    for (final m in moves) {
      final next = g.clone();
      _rawApply(next, m);
      final sc = -_negamax(next, depth - 1, -1000000, 1000000);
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

  static int _negamax(ChessGameState g, int depth, int alpha, int beta) {
    if (g.status == 'checkmate') return -50000 - depth;
    if (g.isOver) return 0;
    if (depth == 0) return _eval(g);

    final moves = legalMoves(g);
    moves.sort((a, b) {
      final ca = g.board[a.to] != null ? (pieceValues[g.board[a.to]!.type] ?? 0) : 0;
      final cb = g.board[b.to] != null ? (pieceValues[g.board[b.to]!.type] ?? 0) : 0;
      return cb.compareTo(ca);
    });
    var best = -1000000;
    for (final m in moves) {
      final next = g.clone();
      _rawApply(next, m);
      final sc = -_negamax(next, depth - 1, -beta, -alpha);
      if (sc > best) best = sc;
      if (best > alpha) alpha = best;
      if (alpha >= beta) break;
    }
    return best;
  }

  static int _eval(ChessGameState g) {
    var score = 0;
    for (var i = 0; i < 64; i++) {
      final p = g.board[i];
      if (p == null) continue;
      final r = i ~/ 8;
      final c = i % 8;
      final center = 3.5 - ((r - 3.5).abs() + (c - 3.5).abs()) * 0.5;
      final val = (pieceValues[p.type] ?? 0) + (p.type == 'K' ? 0 : (center * 10).round());
      score += p.color == g.turn ? val : -val;
    }
    return score;
  }
}
